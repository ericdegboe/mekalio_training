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
      result = flow.submit(params[:turn], answer, repere: params[:repere].to_s, draft: params[:draft],
        gestures: params[:gestures].to_s.first(180).split.last(12))
      if %w[manquant a_preciser duplicate].include?(result[:status])
        flash[:alert] = @task.submission_notice(result, hint_on_missing: true, fallback: "Complète ta réponse, puis réessaie.")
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
      inline = params[:support_action].blank? && inline_board?
      @study.with_lock do
        @study.consume!(params[:turn])
        support = MekaV2::Pupil::AdaptiveSupport.for(@task, @study, theme: pupil_theme)
        if params[:support_action].present?
          apply_support_action(support)
        else
          raise MekaV2::Pupil::StudyFlow::Stale if support&.notebook_page

          apply_board_gesture(inline)
        end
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
      return head :not_found unless %w[exercise proof demonstration summary].include?(@study.phase) &&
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

    def inline_board?
      request.xhr? && MekaV2::Pupil::ReaderBoard::INLINE_UNITS.include?(@unit.code)
    end

    def apply_support_action(support)
      raise MekaV2::Pupil::StudyFlow::Stale unless support

      support.write_draft!(params[:draft])
      support.act!(params[:support_action])
      @study.save!
    end

    def apply_board_gesture(inline)
      position = Integer(params[:position].to_s, 10, exception: false)
      raise MekaV2::Pupil::StudyFlow::Stale unless @study.answering? && position&.between?(0, 63)

      state = @study.observations.grep(Hash)
      updated, @board, unchanged = MekaV2::Pupil::BoardGesture.apply(@study.presented_exercise,
        theme: pupil_theme, moves: @study.observations.grep(String), position: position, values: params.fetch(:coordinates, []))
      if unchanged
        @gesture_notice = "Ton tracé est déjà à cet endroit. Tu peux choisir une autre position."
        flash[:alert] = @gesture_notice unless inline
      end
      @study.update!(observations: updated + state)
    end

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
      MekaV2::Pupil::LessonExample.new(@lesson, programme.exercises(@unit), theme: pupil_theme).first
    end

    def prepare
      @next_unit = programme.next_unit(@unit)
      @support = MekaV2::Pupil::AdaptiveSupport.for(@task, @study, theme: pupil_theme)
      @board = MekaV2::Pupil::ReaderBoard::EMPTY
      if !@support&.notebook_page && @study.answering? && !@task.audio_blocked? && @task.clips.empty?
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
