# frozen_string_literal: true

module Meka
  # One entry per tactile variant. A FREE or replay session does not change
  # the source role of the item, nor give it the identity of a training card.
  class CiAdapter
    SUBJECTS = { "maths" => "MATH", "lecture" => "READ", "pensee" => "CT" }.freeze

    # Only the initial observation. In particular, the browser has the data
    # to animate the *future* position, pouring, test results and reveals.
    VISIBLE = {
      "maths" => {
        "space" => %i[layout props labels mirror], "pictures" => %i[model turn gap],
        "fill" => %i[capacity model paired icon token], "rows" => %i[a b icon wide],
        "frame" => %i[count capacity icon color], "rank" => %i[row reverse],
        "groups" => %i[a b icon], "cross" => %i[a b icon], "compare" => %i[a b concrete],
        "order" => %i[cards], "hidden" => %i[shown icon], "bond" => %i[total parts flip],
        "bundles" => %i[tens ones], "column" => %i[a b], "bars" => %i[a b],
        "copy" => %i[cells], "grid" => %i[start arrows], "ribbon" => %i[length],
        "scale" => %i[tilt size], "coins" => %i[coins], "purses" => %i[a b]
      },
      "lecture" => { "" => %i[people pictures book counter line] },
      "pensee" => {
        "detail" => %i[objects marks], "compare" => %i[marks widths], "align" => %i[lengths],
        "tiles" => %i[labels multi], "evidence" => %i[shot], "hidden" => %i[cells covers icon],
        "look" => %i[icon action], "witness" => %i[actors icon wall], "track" => %i[icon markers flag],
        "pairs" => %i[rows], "extra" => %i[rows], "tests" => %i[labels multi tests mode]
      }
    }.freeze

    def self.valid_visual?(subject, visual)
      return false unless visual.is_a?(Hash) && visual.values.flatten.none?(Hash)
      renderer = SUBJECTS.key(subject)
      return false unless renderer
      allowed = VISIBLE.fetch(renderer).fetch(visual[:type].to_s, []) + [:type]
      allowed << :separator if subject == "READ"
      (visual.keys - allowed).empty?
    end

    def self.each
      return enum_for(:each) unless block_given?

      Ci::Catalog::SUBJECTS.each_key do |subject|
        Ci::Catalog.units(subject).each do |unit|
          unit.fetch(:skills).each do |skill|
            skill.fetch(:items).each { |item| yield build(subject, unit, skill, item) }
          end
        end
      end
    end

    def self.build(subject, unit, skill, item)
      node = Ci::KnowledgeGraph.node(unit.fetch(:code))
      raise ArgumentError, "Matière incompatible avec le graphe CI" unless SUBJECTS.fetch(subject) == node.fetch("matiere")

      audio_only = subject == "lecture" && Ci::ReadingState.new(item).audio_only?
      scene = item.fetch(:scene, {})
      modality = item.fetch(:ui, "choice")
      renderer = item.slice(:ui, :scene, :options, :audio)
      prompt = item.fetch(:prompt)
      if scene[:moved]
        renderer[:prompt] = prompt
        prompt = "Regarde d’abord les deux images."
      end
      source = { kind: "ci", reference: item[:source] || item.fetch(:code),
                 skill_code: skill.fetch(:code), renderer: renderer }
      # Only the native Ruby renderer uses symbol-valued scene enums. Keep
      # their names private so the portable exercise stays JSON-compatible.
      enums = scene.select { |_, value| value.is_a?(Symbol) }.keys
      source[:renderer_enums] = enums if enums.any?
      interaction = { kind: "ci", control: modality, audio_only: audio_only }
      interaction[:options] = visible_choices(scene, item[:options]) if item[:options]
      Exercise.new(
        code: item.fetch(:code), unit: node.fetch("id"), grade: "CI",
        subject: node.fetch("matiere"), role: item.fetch(:kind),
        source: source,
        skill: skill.fetch(:title), prerequisites: node.fetch("prerequis"), modality: modality,
        steps: [{ scene: subject == "lecture" ? scene[:text].to_s : "",
                  prompt: prompt, audio: audio_only ? nil : item[:audio],
                  visual: initial_visual(subject, scene), mask: false }],
        interaction: Exercise.single(interaction),
        correction: { answer: item.fetch(:answer) },
        pedagogy: { hint: item.fetch(:hint), method: skill.fetch(:method),
                    principle: item.fetch(:principle, skill.fetch(:principle)) }
      )
    end

    # Renderer input is private to the existing CI browser. Never forward
    # this payload to an automated pupil. Use Exercise#public_step instead.
    def self.browser_item(exercise, turn)
      raise ArgumentError unless exercise.source[:kind] == "ci"

      renderer = exercise.source.fetch(:renderer)
      item = renderer.merge(
        code: exercise.code, prompt: renderer.fetch(:prompt) { exercise.steps.first.fetch(:prompt) },
        answer: exercise.correction.fetch(:answer)
      )
      payload = Ci::Catalog.public_item(item, turn).deep_dup
      exercise.source.fetch(:renderer_enums, []).each do |name|
        scene = payload.fetch(:scene)
        scene[name.to_sym] = scene.fetch(name.to_sym).to_sym
      end
      payload
    end

    # CI options may be answer-first or enumerate whole permutations.
    # Project the unordered tiles the pupil can touch, never the assembled
    # word to be heard or an answer-first list.
    def self.visible_choices(scene, options)
      return options.first.split(scene[:order]).sort if scene.key?(:order)
      return scene[:labels].sort if scene[:multi] && scene[:labels]
      options.sort
    end
    private_class_method :visible_choices

    def self.initial_visual(subject, scene)
      type = scene[:type].to_s
      view = scene.slice(*VISIBLE.fetch(subject).fetch(type, []))
      view[:type] = type unless type.empty?
      case subject
      when "lecture"
        # The source lists choices with the right answer first. The browser
        # keys pictures by their labels and shuffles choices for each turn.
        view[:pictures] = view[:pictures].sort_by(&:first) if view[:pictures]
        view[:separator] = scene[:order] if scene.key?(:order)
      when "pensee"
        view[:marks] = view.fetch(:marks).reverse if scene[:moved]
        view.delete(:tests) if %w[dry predict].include?(view[:mode])
      end
      view
    end
    private_class_method :initial_visual
  end
end
