module Eleve
  class UnitsController < BaseController
    before_action :require_profile
    before_action :load_unit
    before_action :load_study, except: %i[show start example_audio]

    def show
      @study = profile.studies.find_by(curriculum_unit: @unit)
      @progress = MekaV2::Pupil::Progress.for_unit(@unit, @study)
      @lesson = @unit.lessons.order(version_number: :desc).first!
      @next_unit = programme.next_unit(@unit)
      @course_text = course_text
      @course_preview = MekaV2::VisualMaterial.course(@lesson, "visual") if @unit.grade_level.code == "CI"
      @course_preview&.merge!("courseUnit" => @unit.code) if @unit.subject == "CT"
      @course_board = MekaV2::Pupil::ReaderBoard.course(@lesson, theme: pupil_theme, constructed: params[:construction] == "1") unless @course_preview
      examples = MekaV2::Pupil::GuidedExample.new(@lesson, theme: pupil_theme)
      @example_count = examples.count
      @example_number = params[:exemple].to_s.to_i
      @example_number = 1 unless (1..@example_count).cover?(@example_number)
      @guided_example = @example_count.positive? ? examples.fetch(@example_number - 1) : first_guided_example
      if @guided_example&.dig("reading")&.listening
        @example_ticket = @lesson.signed_id(expires_in: 2.hours, purpose: example_purpose(@example_number))
      end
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
      if params[:support_action].present?
        @study.with_lock do
          @study.consume!(params[:turn])
          support = MekaV2::Pupil::AdaptiveSupport.for(@task, @study, theme: pupil_theme)
          raise MekaV2::Pupil::StudyFlow::Stale unless support
          support.act!(params[:support_action])
          @study.save!
        end
        return redirect_to practice_eleve_unit_path(@unit), status: :see_other
      end

      position = Integer(params[:position].to_s, 10, exception: false)
      inline = request.xhr? && MekaV2::Pupil::ReaderBoard::INLINE_UNITS.include?(@unit.code)
      @study.with_lock do
        raise MekaV2::Pupil::StudyFlow::Stale unless %w[exercise proof].include?(@study.phase) &&
          position&.between?(0, 63)
        @study.consume!(params[:turn])
        state = @study.observations.grep(Hash)
        updated, result, unchanged = MekaV2::Pupil::BoardGesture.apply(@study.presented_exercise,
          theme: pupil_theme, moves: @study.observations.grep(String), position: position, values: params.fetch(:coordinates, []))
        if unchanged
          @gesture_notice = "Ton tracé est déjà à cet endroit. Tu peux choisir une autre position."
          flash[:alert] = @gesture_notice unless inline
        end
        @study.update!(observations: updated + state)
        @board = result
      end
      if inline
        prepare_coverage
        return render partial: "board"
      end
      redirect_to practice_eleve_unit_path(@unit), status: :see_other
    rescue MekaV2::Pupil::StudyFlow::Stale, MekaV2::Pupil::AdaptiveSupport::Unavailable
      stale_turn
    end

    def stimulus
      return head :not_found unless %w[exercise proof].include?(@study.phase) &&
        ActiveSupport::SecurityUtils.secure_compare(@study.turn_token, params[:tour].to_s)
      slot = Integer(params[:slot].to_s, 10, exception: false)
      return head :not_found if @task.audio_blocked? || !slot&.between?(0, @task.clips.size - 1)

      play_clip(@task.clips.fetch(slot))
    end

    # The lesson has no exercise turn. Bind its short-lived ticket to
    # the current pupil, visible unit, edition and particular example.
    def example_audio
      return head :not_found unless @unit.subject == "READ"

      @lesson = @unit.lessons.order(version_number: :desc).first!
      number = params[:exemple].to_i
      return head :not_found unless Lesson.find_signed(params[:ticket].to_s, purpose: example_purpose(number)) == @lesson

      reading = MekaV2::Pupil::ReadingExample.new(@lesson, number - 1)
      slot = Integer(params[:slot].to_s, 10, exception: false)
      return head :not_found unless slot&.between?(0, reading.clips.size - 1)

      play_clip(reading.clips.fetch(slot))
    end

    private

    def example_purpose(number)
      "lecture/#{profile.id}/#{@unit.id}/#{@lesson.cache_key_with_version}/#{number}"
    end

    def play_clip(clip)
      bytes = MekaV2::Pupil::Voice.synthesize(MekaV2::Pupil::Voice.transcript(clip))
      return head :service_unavailable unless bytes

      response.headers["Cache-Control"] = "private, no-store"
      send_data bytes, type: "audio/wav", disposition: "inline"
    end

    def programme = MekaV2::Pupil::Programme

    def load_unit
      @unit = programme.units.find(params[:id])
    end

    def load_study
      @study = profile.studies.includes(exercise: :lesson).find_by(curriculum_unit: @unit)
      return redirect_to eleve_unit_path(@unit), status: :see_other unless @study

      @task = MekaV2::Pupil::Task.new(@study.presented_exercise, study: @study)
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
      if worked
        return worked unless @unit.subject == "READ"

        index = @lesson.worked_examples.index(worked)
        board = MekaV2::Pupil::ReaderBoard.reading_example(@lesson, index, theme: pupil_theme)
        if @unit.code == "R-CM1-T07" && board["document"]
          example = @lesson.autonomy_contract.fetch("lesson_cards").find { |card| card["slot"] == "example" && card["index"] == index + 1 }
          worked = worked.merge("steps" => MekaV2::Pupil::ReadingDocument.book_steps(worked.fetch("steps"), example.fetch("data")))
        end
        return worked.merge("board" => board)
      end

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
      @support = MekaV2::Pupil::AdaptiveSupport.for(@task, @study, theme: pupil_theme)
      @board = MekaV2::Pupil::ReaderBoard::EMPTY
      if %w[exercise proof].include?(@study.phase) && !@task.audio_blocked? && @task.clips.empty?
        @board = @task.board(theme: pupil_theme, moves: @study.observations.grep(String))
        @support = nil if @support&.physical? && @board.fetch("drawings").empty?
        prepare_coverage
      end
      @submission = @study.last_submission
      @guidance = flow.guidance(@task)
      @steps = matching_visual_steps if @support && @study.phase == "demonstration"
    end

    def matching_visual_steps
      steps = MekaV2::Pupil::VisualDemonstration.new(@support).steps
      steps if @guidance == steps
    rescue MekaV2::Pupil::AdaptiveSupport::Unavailable
      nil
    end

    def prepare_coverage
      support = @task.support
      @coverage = @task.table_coverage(support) if support&.dig("type") == "tableau"
    end

    def stale_turn
      redirect_to practice_eleve_unit_path(@unit), status: :see_other, alert: "L’exercice a déjà avancé. Reprends ici."
    end
  end
end
