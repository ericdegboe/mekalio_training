# One persistent cursor per subject. Only the server chooses exercises and validates progress.
class Ci::Path
  attr_reader :child, :subject, :units, :state

  def initialize(child, subject, today: Date.current)
    @child = child
    @subject = subject
    @units = Ci::Catalog.units(subject)
    @state = child.progress.fetch(subject, {}).deep_dup
    @today = today.iso8601
  end

  def self.overview(child)
    paths = Ci::Catalog::SUBJECTS.keys.map { |s| new(child, s) }
    recommended = paths.reject { |p| p.current.nil? }.min_by do |p|
      [p.current[:role] == "RET" ? 0 : 1, p.state["last_day"] == Date.current.iso8601 ? 1 : 0, p.state["last_at"].to_s]
    end
    { id: child.id, nickname: child.nickname, avatar: child.avatar, recommended: recommended&.subject,
      subjects: paths.map(&:summary) }
  end

  def status(skill)
    state.fetch("skills", {}).fetch(skill[:code], {})
  end

  def mastered?(skill)
    status(skill)["passed"] == true
  end

  def due?(skill)
    mastered?(skill) && status(skill)["due"].to_s.present? && status(skill)["due"] <= @today
  end

  def first_open
    units.index { |u| u[:skills].any? { |s| !mastered?(s) } } || units.size
  end

  def summary
    position = first_open
    { key: subject, can_review: !state["active"] && current&.dig(:role) != "RET", title: Ci::Catalog::SUBJECTS.fetch(subject), total: units.size,
      completed: units.count { |u| u[:skills].all? { |s| mastered?(s) } },
      current: current&.dig(:unit, :code), due: units.sum { |u| u[:skills].count { |s| due?(s) } },
      levels: units.map.with_index do |unit, n|
        skills = unit[:skills]
        { code: unit[:code], title: unit[:title], locked: n > [position, state["opened"].to_i].max,
          passed: skills.all? { |s| mastered?(s) }, skills: skills.map do |s|
            st = status(s)
            label = if st["confirmed"] then "Acquis confirmé"
                    elsif due?(s) then "À revoir"
                    elsif mastered?(s) then "Réussi seul"
                    elsif st["ind"] then "Prêt pour le bilan"
                    elsif st["remediate"] then "À consolider"
                    elsif st["trained"] then "En apprentissage"
                    else "À découvrir"
                    end
            { title: s[:title], label: label, passed: mastered?(s), due: st["due"] }
          end }
      end }
  end

  def current
    # A new delayed review cannot interrupt a task already started or an assessment in progress.
    if state["active"]
      unit = units.find { |u| u[:code] == state.dig("active", "unit") }
      return task(unit, unit[:skills].fetch(state.dig("active", "index")), state.dig("active", "role"))
    end
    units.each do |unit|
      due = unit[:skills].find { |s| due?(s) }
      return task(unit, due, "RET") if due
    end
    unit = units[first_open]
    return unless unit
    skill = unit[:skills].find { |s| !mastered?(s) && !status(s)["ind"] }
    return task(unit, skill, status(skill)["trained"] ? "IND" : "PRAC") if skill
    task(unit, unit[:skills].find { |s| !mastered?(s) }, "ASMT")
  end

  def task(unit, skill, role, offset = nil)
    st = status(skill)
    # Replay previously practised formats. The reserved assessment and recall
    # never become practice material.
    if role == "FREE"
      bank = skill[:bank].fetch("IND") + skill[:bank].fetch("PRAC")
      offset = state.dig("reviews", unit[:code]).to_i + st["transfer_offset"].to_i
    else
      bank = skill[:bank].fetch(role)
    end
    item = bank[(offset || st["cycle"].to_i) % bank.size]
    turn = Digest::SHA256.hexdigest([child.id, subject, state["revision"].to_i, role, item[:code], item[:prompt]].join("/"))
    { unit: unit, skill: skill, item: item, role: role, turn: turn, number: st["misses"].to_i + 1, errors: st.fetch("errors", st["misses"]).to_i }
  end

  def payload
    t = current
    return { finished: true } unless t
    unit, skill, role = t.values_at(:unit, :skill, :role)
    skills = unit[:skills]
    exercise = Meka::CiAdapter.build(subject, unit, skill, t[:item])
    result = { subject: subject, unit: unit[:code], title: unit[:title], role: role, label: Ci::Catalog::KINDS.fetch(role),
      turn: t[:turn], number: t[:number], index: skills.index(skill) + 1, total: skills.size,
      exercise: exercise.identity, item: Meka::CiAdapter.browser_item(exercise, t[:turn]) }
    if t[:number] > 1 && child.respond_to?(:attempts)
      prior = child.attempts.where(subject: subject, item_code: t[:item][:code], campaign: t[:campaign]).order(id: :desc).first
      if prior&.outcome == "retry" && prior.number == t[:number] - 1
        result.merge!(workshop: prior.intervention["selected"], vary: prior.intervention["vary"], advice: prior.feedback, attempt_id: prior.id, observation_count: prior.observations.length)
        if prior.observations.any?
          result[:speech] = prior.exchanges.where.not(delivered_text: nil).order(id: :desc).first&.speech
        end
      end
    end
    result
  end

  def review!(code)
    index = units.index { |u| u[:code] == code }
    raise ArgumentError unless index && units[index][:skills].all? { |s| mastered?(s) }
    raise ArgumentError if state["active"] || current&.dig(:role) == "RET"
    state["active"] = { "unit" => code, "index" => 0, "role" => "FREE" }
    bump!
  end

  def advance!(t, correct)
    unit, skill, role = t.values_at(:unit, :skill, :role)
    state["skills"] ||= {}
    st = state["skills"][skill[:code]] ||= {}
    index = unit[:skills].index(skill)
    active = { "unit" => unit[:code], "index" => index, "role" => role }
    state.delete("active")
    outcome = "correct"
    case role
    when "PRAC", "FREE"
      if correct.nil? || (!correct && t[:errors] < 3)
        st["errors"] = t[:errors] + (correct == false ? 1 : 0)
        st["misses"] = t[:number]
        state["active"] = active
        outcome = "retry"
      else
        outcome = correct ? (t[:number] == 1 ? "correct" : "assisted") : "demonstrated"
        st.delete("misses")
        st.delete("errors")
        if role == "FREE"
          st.delete("transfer_offset") if correct
          if !correct
            st["transfer_offset"] = st["transfer_offset"].to_i + 1
            state["active"] = active
          elsif index + 1 < unit[:skills].length
            state["active"] = active.merge("index" => index + 1)
          else
            reviews = state["reviews"] ||= {}
            reviews[unit[:code]] = reviews[unit[:code]].to_i + 1
          end
        else
          st["trained"] = true
          state["active"] = active.merge("role" => "IND")
        end
      end
    when "IND", "ASMT", "RET"
      if correct
        if role == "IND"
          st["ind"] = true
        elsif role == "ASMT"
          st.merge!("passed" => true, "due" => (Date.iso8601(@today) + 3).iso8601)
          st.delete("remediate")
          state["opened"] = [state["opened"].to_i, first_open].max
        else
          st.delete("due")
          st["confirmed"] = true
        end
      else
        st.replace("cycle" => st["cycle"].to_i + 1, "remediate" => true)
        state["active"] = active.merge("role" => "PRAC")
        outcome = "revisit"
      end
    end
    state.merge!("last_day" => @today, "last_at" => Time.current.iso8601(6))
    bump!
    outcome
  end

  def bump!
    state["revision"] = state["revision"].to_i + 1
    child.update!(progress: child.progress.merge(subject => state))
  end
end
