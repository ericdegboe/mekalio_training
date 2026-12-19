class Ci::Answer
  class Stale < StandardError; end
  class Invalid < StandardError; end

  def self.path_class(replay)
    return Ci::GemmaReplay if replay == Ci::GemmaReplay::MODE
    return Ci::TargetedReplay if replay == 6
    return Ci::PilotV2 if replay == 5
    return Ci::PilotReplay if replay == 4
    return Ci::CombinedReplay if replay == 3
    return Ci::DialogueReplay if replay == 2
    replay ? Ci::Replay : Ci::Path
  end

  def initialize(child, subject, tutor: Ci::Tutor, replay: false)
    @child = child
    @subject = subject
    @tutor = tutor
    @path = self.class.path_class(replay)
  end

  def call(turn:, answer:, gestures: {}, help: false, change: false)
    @child.with_lock do
      path = @path.new(@child, @subject)
      @task = path.current
      raise Stale unless @task && turn == @task[:turn]
      role, item, unit, skill = @task.values_at(:role, :item, :unit, :skill)
      guided = %w[PRAC FREE].include?(role)
      raise Invalid unless gestures.is_a?(Hash) && JSON.generate(gestures).bytesize <= 8192
      adaptive = Ci::Harness.adaptive?(@task[:campaign])
      raise Invalid if change && (!help || !adaptive || @task[:number] == 1)
      if help
        raise Invalid unless guided && @task[:number] < (adaptive ? 8 : 4)
        answer = nil
      elsif !answer.is_a?(String) || !(item[:options] ? item[:options].include?(answer) : answer.match?(/\A\d{1,3}\z/))
        raise Invalid
      end
      intent = change ? "change" : "hint" if help
      exercise = Meka::CiAdapter.build(@subject, unit, skill, item)
      correct = answer.nil? ? nil : answer == exercise.correction.fetch(:answer)
      outcome = path.advance!(@task, correct)
      @attempt = @child.attempts.create!(
        campaign: @task[:campaign], subject: @subject, unit: unit[:code], skill: skill[:code], item_code: item[:code],
        curriculum_unit_version: Ci::Catalog.version(unit[:code]), kind: role,
        activity: Meka::CiAdapter.browser_item(exercise, turn).merge(exercise: exercise.identity,
          source: item[:source], title: skill[:title],
          errors: @task[:errors] + (correct == false ? 1 : 0), intent: intent, transfer: @task[:transfer], target_errors: @task[:target_errors]).compact,
        turn: turn, number: @task[:number], gestures: gestures, answer: answer, expected: item[:answer],
        correct: correct, outcome: outcome, guidance: guided ? "pending" : "app",
        feedback: feedback(outcome, skill, item))
      @next = (@task[:campaign] ? @path.new(@child, @subject) : path).payload
    end
    # Never hold the child lock during an inference. Every request has a durable parent.
    @tutor.new(@attempt, @task.except(:target_errors)).call if @attempt.guidance == "pending"
    workshop = @attempt.intervention["selected"]
    @next.merge!(workshop: workshop, vary: @attempt.intervention["vary"], advice: @attempt.feedback, attempt_id: @attempt.id) if @attempt.outcome == "retry"
    @attempt.slice(:id, :outcome, :correct, :feedback, :guidance).merge(next: @next, workshop: workshop, carry: @attempt.intervention["carry"])
  end

  private

  def feedback(outcome, skill, item)
    principle = item.fetch(:principle, skill[:principle])
    case outcome
    when "retry" then @task[:number] == 1 ? item[:hint] : skill[:method]
    when "demonstrated" then "#{skill[:method]} La réponse est « #{item[:answer]} ». Essayons ensemble un autre exemple."
    when "revisit" then "Reprenons cette idée avec un autre exemple."
    when "assisted" then "Bravo, tu as trouvé ! #{principle}"
    else @task[:role] == "PRAC" ? "Bien joué ! #{principle}" : "Bravo !"
    end
  end
end
