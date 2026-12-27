module Admin
  module ExercisesHelper
    REPRESENTATIONS = {
      "concrete" => "Concret", "pictorial" => "Illustration", "bar_model" => "Modèle en barres",
      "abstract" => "Abstraction", "structured" => "Structure", "rule" => "Règle",
      "listen" => "Écoute attentive", "point" => "Pointage du doigt", "compare" => "Comparaison",
      "tokens" => "Manipulation de jetons", "trace" => "Tracé du doigt", "phrase" => "Lecture de la phrase",
      "names" => "Repérage des noms", "action" => "Repérage de l’action", "pair" => "Mise en paire",
      "line" => "Suivi de la ligne", "match" => "Mise en correspondance", "story" => "Fil de l’histoire",
      "steps" => "Lecture par étapes", "pairs" => "Regroupement par paires", "scene" => "Scène complète",
      "clues" => "Recherche d’indices", "together" => "Rapprochement des éléments", "model" => "Modèle de référence",
      "finger" => "Guidage du doigt", "window" => "Fenêtre de lecture", "stroke" => "Suivi du trait",
      "counters" => "Un jeton par mot", "cards" => "Cartes à comparer", "underline" => "Soulignement",
      "start" => "Repérage du début", "letters" => "Ordre des lettres", "slide" => "Déplacement des jetons",
      "cover" => "Partie cachée", "clue" => "Indice à retrouver", "pieces" => "Découpage en morceaux",
      "last" => "Dernier élément", "word" => "Mot entier", "block" => "Groupe de lettres",
      "whole" => "Vue d’ensemble", "frame" => "Une image à la fois", "next" => "Élément suivant",
      "hide" => "Masquer et révéler", "side" => "Cartes côte à côte", "text" => "Texte complet",
      "follow" => "Suivi des mots", "pause" => "Repérage des pauses", "rows" => "Lecture par ligne",
      "look" => "Observation des dessins", "mime" => "Mime", "panorama" => "Toutes les images",
      "mask" => "Cache de lecture", "hands" => "Mise en scène avec les mains", "try" => "Essai mental",
      "ear" => "Écoute à son rythme", "sort" => "Tri et regroupement", "shapes" => "Formes à comparer",
      "dots" => "Un point par syllabe", "track" => "Suivi des lettres", "ending" => "Écoute de la fin",
      "taps" => "Frappes rythmiques", "trail" => "Suivi des syllabes", "token" => "Jeton de remplacement",
      "edges" => "Bords du mot", "ribbon" => "Ruban de mots", "marker" => "Jeton repère",
      "tiles" => "Jetons en ordre", "swap" => "Échange de jetons", "flow" => "Enchaînement des sons",
      "points" => "Un point par son", "join" => "Association", "path" => "Parcours du doigt",
      "page" => "Observation de la page", "edge" => "Bord de départ", "zoom" => "Agrandissement",
      "gesture" => "Geste à reproduire", "observe" => "Observation des couvertures", "focus" => "Détail par détail"
    }.freeze

    def representation_label(rep)
      REPRESENTATIONS.fetch(rep["id"]) { rep.fetch("description").split(/[.!?]/).first.truncate(46) }
    end

    def field_description(payload, field)
      unless field["type"] == "selection_multiple"
        return { "choix" => "Choix unique", "entier" => "Nombre entier", "ordre" => "Remise en ordre" }
          .fetch(field["type"], field["type"])
      end
      count = field["expected_count"] || field["selection_count"] || expected_selections(payload, field.fetch("id"))
      return "Choix multiples" unless count
      count == 1 ? "Choix multiples · 1 réponse attendue" : "Choix multiples · #{count} réponses attendues"
    end

    # Keep each count with its object, even on a phone. Preserve the original
    # characters so copying the story and reading it aloud use the same text.
    def matching_scene(text)
      if (question = text.match(/Combien [^?]+\?\z/))
        return safe_join([collection_text(question.pre_match), tag.strong(collection_text(question[0]), class: "story-question")])
      end
      collection_text(text)
    end

    def collection_text(text)
      groups = /(\d+ \p{L}+(?: [?:!])?|\p{L}+(?:-\p{L}+)+(?: [?:!])?|[\p{L}\d]+ [?:!])/
      safe_join(text.split(groups).map.with_index do |part, i|
        i.odd? ? tag.span(part, class: "story-group") : part
      end)
    end

    # Editorial guidance only. The sealed template owns the constraints.
    def calculation_advice(family)
      case family
      when "remove_show" then "Retirez au plus la quantité de départ. Si le panier est vide après le retrait, mettez higher à 1."
      when "remove_empty" then "Retirez tout ou la moitié du départ arrondie à l’entier inférieur."
      when "remove_check" then "Retirez au plus la quantité de départ."
      when "split_parts" then "La quantité du panier A (upper) ne peut pas dépasser le total (whole)."
      when "gap_left", "gap_right" then "La quantité visible (known) ne peut pas dépasser le total (whole)."
      when "via_ten" then "Le nombre ajouté ou retiré (move) doit permettre de passer de l’autre côté de 10."
      when "swap_sum" then "Choisissez deux quantités différentes pour un total de 10 au maximum."
      end
    end

    def reading_parameters(exercise)
      Array(exercise.payload.dig("steps", 0, "data", "parameters")).to_h { |p| p.values_at("id", "value") }
    end

    def reading_instructions(exercise, parameters)
      bank = exercise.template_payload&.dig("variables", "case", "source").to_s
      riddle = bank.start_with?("meanings.") || %w[new_words rare_words].include?(bank)
      script = parameters["instruction_script"].to_s.strip
      prompt = exercise.payload.dig("steps", 0, "prompt").to_s.strip
      cues = []
      if script.present? && (riddle || script.squish != prompt.squish)
        cues << { role: "Consigne", field_id: "instruction", text: script }
      end
      Array(exercise.payload.dig("interaction", "fields")).each do |field|
        text = parameters["instruction_script_#{field['id']}"].to_s.strip
        cues << { role: field["label"], field_id: field["id"], text: text } if text.present?
      end
      cues
    end

    # Only suppress audio legends already represented by actual stimuli.
    def reading_legend?(support, stimuli)
      return false unless support["type"] == "texte_partage" && support["title"] == "À écouter" && stimuli.any?

      labels = support["text"].to_s.split(/[·\n]/).map(&:strip)
      paired_cards = labels.all? { |label| label.match?(/\ACarte \d+\z/) } && labels.size * 2 == stimuli.size
      return false unless labels.size == stimuli.size || paired_cards

      labels.all? do |label|
        label.match?(/\A(?:(?:Histoire|Question|Choix|Écoute|Carte|Son|Modèle|Phrase|Mot|Morceau|Ancien|Nouveau|But)(?: \d+)?|\d+|[●▲■◆]|Mot \(▲ ■\))\z/)
      end
    end

    def reading_stimuli(exercise)
      stimuli = exercise.speech_specs.select { |s| s["stimulus_id"] }
      return [] if stimuli.empty?
      stimuli = stimuli.sort_by { |s| s["field_id"].delete_prefix("audio_").to_i } if stimuli.all? { |s| s["field_id"].match?(/\Aaudio_\d+\z/) }
      roles = spoken_roles(exercise.payload, stimuli.size)
      stimuli.each_with_index.map do |spec, i|
        field = exercise.payload.dig("interaction", "fields").find { |f| f["id"] == spec["field_id"] }
        detail = spec["stimulus_spec"] || {}
        { role: field&.fetch("label") || roles[i] || "Son #{i + 1}", field_id: spec["field_id"],
          id: spec.fetch("stimulus_id"), text: detail["studio_text"].presence || spec["text"].presence || detail["text"],
          ipa: detail["ipa"].presence || spec["ipa"], articulation: detail["articulation_fr"] }
      end
    end

    # Keep the story and questions here. Each spoken option belongs to its own
    # card, even when two different cards have identical transcripts.
    def reading_context(exercise, stimuli)
      return stimuli unless exercise.vision_sheet

      slots = exercise.vision_sheet.fetch("scenes").values.flatten.filter_map { |tile| tile["slot"] }
      stimuli.reject { |cue| slots.include?(cue[:field_id]) }
    end

    def reading_text(text, params, options: [])
      numbered = options.any? && options.each_with_index.all? { |label, i| label == "Case #{i + 1}" }
      return text unless numbered || params.keys.any? { |key| key.start_with?("framed_", "underline", "weight_", "split_after_") }
      # The CI tokenizer treats the elided article as a token and preserves
      # its apostrophe. Punctuation and separators never occupy a position.
      pattern = params["framed_token"] ? /(l’|\p{L}+)/i : /(\p{L}+)/
      lines = text.split("\n")
      safe_join(lines.each_with_index.map do |line, row|
        if numbered && row == lines.size - 1
          cases = reading_cases(line, params, row, options.size)
          next cases if cases
        end
        number = 0
        safe_join(line.split(pattern).map.with_index do |part, index|
          next part if index.even?
          number += 1
          classes = []
          classes << "framed-word" if row.zero? && [params["framed_word"], params["framed_token"]].include?(number)
          classes << "underlined-word" if row.zero? && params["underlined_word"] == number
          style = params["weight_line#{row + 1}_#{number}"]
          classes << "weight-#{style}" if %w[regular bold].include?(style)
          word = row == lines.size - 1 ? reading_segments(part, number, params) : part
          classes.empty? ? word : tag.span(word, class: classes)
        end)
      end, tag.br)
    end

    def reading_option(option, field, number, params)
      style = params["weight_#{field['id']}_#{number}"]
      value = %w[word parts].include?(field["id"]) ? reading_segments(option, number, params) : option
      %w[regular bold].include?(style) ? tag.span(value, class: "weight-#{style}") : value
    end

    def reading_segments(word, number, params)
      if (position = params["underline_word_#{number}"])
        index = position - 1
        safe_join([word[0...index], tag.u(word[index], class: "underlined-letter"), word[position..]])
      elsif (split = params["split_after_#{number}"])
        safe_join([word[0...split], tag.span("", class: "split-mark", aria: { hidden: true }), word[split..]])
      else
        word
      end
    end

    def spoken_roles(payload, total)
      lines = payload.dig("source", "support", "text").to_s.lines
      fields = payload.dig("interaction", "fields")
      roles = lines.each_with_index.flat_map do |line, i|
        tokens = line.strip.split(/\s*·\s*/)
        counts = tokens.tally
        seen = Hash.new(0)
        tokens.map do |token|
          seen[token] += 1
          role = token.match?(/\A\d+\z/) ? "Carte #{token}" : token
          role = "Son" if token == "●" && counts[token] > 1
          if counts[token] > 1
            role += (token.match?(/\A\d+\z/) ? " · son " : " ") + seen[token].to_s
          end
          lines.size > 1 && fields.size == lines.size ? "#{fields[i]['label']} · #{role}" : role
        end
      end
      return roles if roles.size == total
      if roles.size * 2 == total && roles.all? { |role| role.start_with?("Carte ") }
        return roles.flat_map { |role| ["#{role} · son 1", "#{role} · son 2"] }
      end
      []
    end

    def scene_description(tile)
      case tile.fetch("kind")
      when "audio" then "Choix à écouter"
      when "motion" then "L’enfant #{tile.fetch('action')}"
      when "object" then tile.fetch("element")
      when "space" then tile.values_at("element", "relation", "landmark").join(" ")
      when "strip" then tile.fetch("items").join(" → ")
      when "command", "gesture" then tile.values_at("action", "element").compact.join(" ")
      when "cover" then "Livre avec #{tile.fetch('element')}"
      when "symbol", "page"
        { "tree" => "arbre", "type_area" => "texte", "next" => "flèche", "speaker" => "haut-parleur" }.fetch(tile["symbol"], tile["symbol"])
      end
    end

    def exercise_satin_artwork(exercise)
      @satin_inventory ||= MekaV2::SvgLibrary.open
      return {} unless @satin_inventory

      catalogue = MekaV2::SatinLibrary.open
      @satin_inventory.asset_ids_for(exercise.code).filter_map do |id|
        artwork = catalogue.exercise_artwork(id)
        next unless artwork

        preview = artwork[:preview]
        placements = artwork.fetch(:placements).map do |placement|
          placement.except("asset").merge("url" => admin_satin_asset_image_path(placement.fetch("asset")))
        end
        [id, { preview: (admin_satin_asset_image_path(preview.fetch("id")) if preview), placements: placements }]
      end.to_h
    end

    private

    # Only the response line is numbered. Leave the original text intact if
    # it cannot be matched one-to-one to the case buttons.
    def reading_cases(line, params, row, count)
      tokens = line.split(/[[:space:]·]+/).reject { |word| %w[« »].include?(word) }
      tokens = tokens.flat_map { |word| word.split(/(?<=l’)/i) } if params["framed_token"]
      return unless tokens.size == count

      cells = tokens.each_with_index.map do |token, i|
        number = i + 1
        weight = params["weight_line#{row + 1}_#{number}"]
        classes = ["case-value"]
        classes << "weight-#{weight}" if %w[regular bold].include?(weight)
        value = tag.span(reading_segments(token, number, params), class: classes)
        tag.span(tag.small(number) + value, class: "reading-case")
      end
      tag.span(safe_join(cells), class: "reading-cases")
    end

    def expected_selections(payload, id)
      payload.fetch("steps").each do |step|
        parameters = Array(step.dig("data", "parameters")).to_h { |p| p.values_at("id", "value") }
        next if parameters["expected_count_field"] && parameters["expected_count_field"] != id
        return parameters["expected_count"] if parameters["expected_count"]
      end
      # Older CT boards only record this count in the control set. Never display its contents.
      control = Array(payload.dig("correction", "controls")).find { |c| c["field"] == id && c["rule"] == "selection_multiple" }
      control&.fetch("reference", nil)&.size
    end
  end
end
