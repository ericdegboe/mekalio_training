# A closed, non-graded sequence. No old workshop positions enter these steps.
class Ci::DemonstrationPlan
  def self.build(task, attempt)
    item = task.fetch(:item)
    scene = item[:scene] || {}
    answer = attempt.expected
    prompt = item[:prompt]
    reading = Ci::ReadingState.new(item)
    idea = item[:principle] || task.dig(:skill, :principle)
    if (m = prompt.match(/\A(\d+) ([+−]) (\d+) = \?\z/))
      a, b = m[1].to_i, m[3].to_i
      if m[2] == "+" && a.between?(1,9) && b.between?(1,9) && a+b > 10
        n = 10-a
        return { family: "box", a: a, b: b, steps: ["#{a} + #{n} = 10", "#{b} = #{n} + #{b-n}", "10 + #{b-n} = #{answer}"],
          summary: "#{a} et #{n} font dix. Il reste #{b-n}. Dix et #{b-n} font #{answer}." }
      elsif m[2] == "−" && a.between?(11,19) && a-b < 10
        return { family: "track", points: [a, 10, a-b], steps: ["#{a} − #{a-10} = 10", "10 − #{10-a+b} = #{answer}"],
          summary: "De #{a}, on recule de #{a-10} jusqu’à dix, puis de #{10-a+b}. On arrive à #{answer}." }
      else
        return { family: "calculation", steps: [task.dig(:skill, :method), prompt.sub("?", answer)], summary: "#{prompt.sub("?", answer)}. #{idea}" }
      end
    end
    if reading.sound?
      suffix = reading.after
      reason = suffix.empty? ? "Le groupe termine le mot." : "Juste après le groupe, on voit « #{suffix.first} »."
      return { family: "letters", before: reading.before, after: suffix, group: answer,
        steps: [reason, "On écrit « #{answer} ».", reading.word], summary: "#{reason} On écrit « #{answer} » dans « #{reading.word} »." }
    end
    if scene[:type] == "detail"
      side = answer.split(" · ").first
      i = side == "À droite" ? 1 : 0
      detail = scene[:marks][i]
      return { family: "detail", objects: scene[:objects], marks: scene[:marks], index: i,
        steps: ["Observe les deux images.", "#{side}, le dessin #{detail} est la preuve."], summary: "#{side}, le dessin #{detail} montre le détail cherché." }
    end
    if scene[:type] == "tiles" && !scene[:multi] && prompt.include?("une seule")
      criteria = Ci::CardRules.criteria(prompt)
      reason = { "🟥" => "Le carré rouge est rouge et il n’est pas rond.",
        "🟦🥁" => "La carte montre un tambour, mais elle est carrée.",
        "🟨•" => "La carte est carrée et elle a un point. Seul le point convient.",
        "🟦☀️" => "La carte est carrée et elle a un soleil, sans étoile.",
        "🥣☀️" => "On voit un bol et un soleil, sans fleur." }.fetch(answer, "La carte #{answer} vérifie une seule règle.")
      return { family: "rules", cards: item[:options].sort, steps: [criteria.join(" ou "), "On écarte les cartes qui vérifient les deux règles ou aucune.", reason],
        summary: "#{reason} La réponse est #{answer}." } if criteria.size == 2
    end
    if attempt.subject == "lecture"
      evidence = (scene[:text] || item[:audio]).to_s.split(/(?<=[.!?])\s+/).find { |s| s.include?(answer) && !s.end_with?("?") }
      complete = reading.word || evidence
      return { family: "reading", steps: [complete || task.dig(:skill, :method), "La réponse est « #{answer} »."],
        summary: "#{complete || idea} La réponse est « #{answer} »." }
    end
    { family: "example", steps: [task.dig(:skill, :method), idea, "La réponse est « #{answer} »."].compact.uniq,
      summary: "#{idea} La réponse est « #{answer} »." }
  end
end
