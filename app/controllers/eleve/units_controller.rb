module Eleve
  class UnitsController < BaseController
    before_action :require_profile
    before_action :load_unit
    before_action :load_study, except: %i[show start]

    def show
      @study = profile.studies.find_by(curriculum_unit: @unit)
      @progress = MekaV2::Pupil::Progress.for_unit(@unit, @study)
      @lesson = @unit.lessons.order(version_number: :desc).first!
      @next_unit = programme.next_unit(@unit)
      @course_text = course_text
      @course_preview = MekaV2::VisualMaterial.course(@lesson, "visual") if @unit.grade_level.code == "CI"
      @course_preview&.merge!("courseUnit" => @unit.code) if @unit.subject == "CT"
      @course_board = MekaV2::Pupil::ReaderBoard.course(@lesson, theme: pupil_theme, constructed: params[:construction] == "1") unless @course_preview
      @guided_example = first_guided_example
    end

    def start
      MekaV2::Pupil::StudyFlow.start(profile, @unit)
      redirect_to practice_eleve_unit_path(@unit), status: :see_other
    end

    def practice
      @progress = MekaV2::Pupil::Progress.for_unit(@unit, @study)
      prepare
    end

    def answer
      values = params[:answer]
      answer = @task.decode(values.respond_to?(:to_unsafe_h) ? values.to_unsafe_h : {})
      result = flow.submit(params[:turn], answer, repere: params[:repere].to_s,
        gestures: params[:gestures].to_s.first(180).split.last(12))
      if %w[manquant a_preciser].include?(result[:status])
        field = @task.fields.find { |item| result[:fields]&.fetch(item.fetch("id"), nil) == result[:status] }
        flash[:alert] = result[:message] || (field && @task.answer_instruction(field)) || "Complète ta réponse, puis réessaie."
      end
      redirect_to practice_eleve_unit_path(@unit), status: :see_other
    rescue MekaV2::Pupil::StudyFlow::Stale
      stale_turn
    end

    def advance
      flow.advance(params[:turn])
      redirect_to practice_eleve_unit_path(@unit), status: :see_other
    rescue MekaV2::Pupil::StudyFlow::Stale
      stale_turn
    end

    def gesture
      position = Integer(params[:position].to_s, 10, exception: false)
      @study.with_lock do
        raise MekaV2::Pupil::StudyFlow::Stale unless %w[exercise proof].include?(@study.phase) &&
          position&.between?(0, 63) && @study.observations.size < 24
        @study.consume!(params[:turn])
        board = MekaV2::Pupil::ReaderBoard.new(@study.presented_exercise, theme: pupil_theme, moves: @study.observations).call
        raise MekaV2::Pupil::StudyFlow::Stale unless board.fetch("moves")[position]
        inputs = board.dig("controls", position, "inputs") || []
        values = params.fetch(:coordinates, [])
        raise MekaV2::Pupil::StudyFlow::Stale unless values.is_a?(Array) && values.size == inputs.size

        coordinates = inputs.each_with_index.map do |(_, maximum, minimum), i|
          number = Integer(values[i].to_s, 10, exception: false)
          raise MekaV2::Pupil::StudyFlow::Stale unless number&.between?(minimum || 0, maximum)
          number
        end
        updated = @study.observations + [["p2", position, *coordinates].join(":")]
        result = MekaV2::Pupil::ReaderBoard.new(@study.presented_exercise, theme: pupil_theme, moves: updated).call
        raise MekaV2::Pupil::StudyFlow::Stale if result == MekaV2::Pupil::ReaderBoard::EMPTY
        @study.update!(observations: updated)
      end
      redirect_to practice_eleve_unit_path(@unit), status: :see_other
    rescue MekaV2::Pupil::StudyFlow::Stale
      stale_turn
    end

    def stimulus
      return head :not_found unless %w[exercise proof].include?(@study.phase) &&
        ActiveSupport::SecurityUtils.secure_compare(@study.turn_token, params[:tour].to_s)
      slot = Integer(params[:slot].to_s, 10, exception: false)
      return head :not_found if @task.audio_blocked? || !slot&.between?(0, @task.clips.size - 1)

      clip = @task.clips.fetch(slot)
      bytes = MekaV2::Pupil::Voice.synthesize(MekaV2::Pupil::Voice.transcript(clip))
      return head :service_unavailable unless bytes

      send_data bytes, type: "audio/wav", disposition: "inline"
    end

    private

    def programme = MekaV2::Pupil::Programme

    def load_unit
      @unit = programme.units.find(params[:id])
    end

    def load_study
      @study = profile.studies.includes(exercise: :lesson).find_by(curriculum_unit: @unit)
      return redirect_to eleve_unit_path(@unit), status: :see_other unless @study

      @task = MekaV2::Pupil::Task.new(@study.presented_exercise)
    end

    def flow = MekaV2::Pupil::StudyFlow.new(@study, theme: pupil_theme)

    def course_text
      native = @lesson.autonomy_contract.fetch("native_course", {})
      representations = @lesson.representations
      [native.values_at("definition", "rule"), representations["concrete"],
        representations["rule"], @lesson.classroom_method, @unit.objective].filter_map do |source|
        lines = Array(source).grep(String).flat_map(&:lines).map(&:strip).reject do |line|
          line.blank? || line.match?(/garder sous les yeux|tous les choix|aperçu|interface|bouton|écran|zone de réponse/i)
        end.uniq
        lines.first(2).join(" ").presence
      end.first
    end

    def first_guided_example
      exercises = programme.exercises(@unit).pluck(Arel.sql("payload #> '{steps,0}'"), Arel.sql("payload #> '{source,support,rows}'"))
      compound = ->(text) { text.to_s.downcase.gsub(/[^[:alnum:]]/, "") }
      situations = exercises.map { |step, _| compound.call(step["scene"]) }.select { |text| text.size > 16 }
      worked = @lesson.worked_examples.find do |example|
        problem = compound.call(example["problem"])
        example["answer"].is_a?(String) && example["answer"].present? && problem.present? &&
          situations.none? { |scene| problem.include?(scene) }
      end
      return worked if worked

      # Native levels can share an instruction with a task while using a
      # different set of measurements. Only show them with their own board.
      native = @lesson.autonomy_contract.fetch("native_course", {})
      problems = exercises.map { |step, _| compound.call(step.values_at("scene", "prompt").join) }
      rows = exercises.map(&:last).compact
      candidates = Array(native["examples"]).filter_map do |item|
        view, demo = item.values_at("view", "demo")
        next unless view && demo && demo["answer"].is_a?(String) && demo["answer"].present?

        problem = view.values_at("scene", "prompt").compact_blank.join(" ")
        data = view.dig("support", "rows")
        next if problem.blank? || (data.present? && rows.include?(data))

        index = Array(native["levels"]).index { |level| level["view"] == view } if data.present?
        repeated = problems.include?(compound.call(problem))
        next if repeated && index.nil?

        [repeated, index, demo.slice("steps", "answer").merge("problem" => problem)]
      end
      candidates.sort_by { |repeated, _, _| repeated ? 1 : 0 }.each do |repeated, index, example|
        if index
          board = MekaV2::Pupil::ReaderBoard.example(@lesson, index, theme: pupil_theme)
          next if repeated && board.fetch("drawings").empty?
          example["board"] = board
        end
        return example
      end
      nil
    end

    def prepare
      @next_unit = programme.next_unit(@unit)
      @board = MekaV2::Pupil::ReaderBoard::EMPTY
      if %w[exercise proof].include?(@study.phase) && !@task.audio_blocked? && @task.clips.empty?
        @board = MekaV2::Pupil::ReaderBoard.new(@task.exercise, theme: pupil_theme, moves: @study.observations).call
        support = @task.support
        @coverage = @task.table_coverage(support) if support&.dig("type") == "tableau"
      end
      @submission = @study.last_submission
      @guidance = flow.guidance(@task)
    end

    def stale_turn
      redirect_to practice_eleve_unit_path(@unit), status: :see_other, alert: "L’exercice a déjà avancé. Reprends ici."
    end
  end
end
