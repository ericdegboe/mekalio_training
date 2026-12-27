require "open3"

module MekaV2
  class Resolver
    def self.call(exercises, changes = {})
      exercises.group_by { |e| e.curriculum_unit.subject }.each do |subject, group|
        new(subject, group).resolve!(changes)
      end
    end

    def initialize(subject, group)
      @subject, @group = subject, group
    end

    def resolve!(changes)
      unless @group.all? { |exercise| exercise.curriculum_unit.code.include?("-CI-") }
        raise ArgumentError, "La référence scellée est consultable en relecture"
      end
      Sources.verify!(@subject, grade: "CI")
      jobs = @group.map do |exercise|
        raise ArgumentError unless exercise.template_engine == Importer::ENGINES.fetch(@subject)
        edit = changes.fetch(exercise.code, {})
        defaults = exercise.template_defaults
        args = if edit.key?("reference_seed")
          { seed: edit.fetch("reference_seed") }
        else
          { inputs: defaults.fetch("reference_inputs").merge(edit.fetch("reference_inputs", {})) }
        end
        args.merge(unit: exercise.curriculum_unit.code, code: exercise.code, template: exercise.template_payload.except("schema"))
      end
      input = JSON.generate(subject: @subject, banks: banks, jobs: jobs)
      out, error, status = Open3.capture3("python3", "-B", Rails.root.join("script/meka_v2_resolve.py").to_s, stdin_data: input)
      raise ArgumentError, "Résolution refusée · #{error.lines.last.to_s.first(240)}" unless status.success?
      results = JSON.parse(out)
      raise ArgumentError if results.size != @group.size
      @group.zip(results).each { |e, row| assign(e, row) }
    end

    def words
      LexicalEntry.where(active: true, language: "fr").where("? = ANY(subject_scopes)", @subject)
        .sort_by { |w| w.metadata.fetch(@subject).fetch("position") }.map do |word|
          word.attributes.slice("singular", "plural", "category", "onset").merge(
            "gender" => word.gender == "n" ? "u" : word.gender, "id" => word.metadata.fetch(@subject).fetch("id"))
        end
    end

    private

    def banks
      codes = @group.flat_map { |e| e.template_defaults.fetch("variable_bank_codes") }.uniq
      rows = VariableBank.where(active: true, subject: @subject, code: codes).to_a
      raise ArgumentError, "Banque indisponible" if rows.size != codes.size
      rows.to_h do |row|
        data = row.entries
        if row.code == "#{@subject}-LEXICON" && @subject != "READ"
          data = data.merge("entries" => words)
        end
        [row.constraints.fetch("source"), data]
      end
    end

    def assign(exercise, row)
      payload = Document.compile(row.fetch("batch")).fetch(exercise.code)
      raise ArgumentError, "Unité différente" unless payload["unit"] == exercise.curriculum_unit.code
      probes = Grading.validate_probes(payload, row.fetch("probes"))
      raise ArgumentError, "Sonde positive manquante" unless probes.any? { |p| p["expected"] == "juste" }
      defaults = exercise.template_defaults.merge("reference_seed" => row["seed"], "reference_inputs" => row["inputs"])
      exercise.template_defaults = defaults
      scripts = row.fetch("scripts")
      if @subject == "READ"
        scripts = ReadingStimuli.resolve(scripts, exercise.lesson.autonomy_contract)
        exercise.vision_sheet = ReadingScenes.build(payload, row["scenes"], defaults.fetch("variable_bank_codes"), scripts)
        if exercise.payload == payload
          exercise.speech_specs = Importer.lock_speech(ReadingStimuli.resolve(exercise.speech_specs, exercise.lesson.autonomy_contract))
        end
      end
      return if exercise.payload == payload
      exercise.assign_attributes(payload: payload, revision: Meka::Exercise.digest(payload), probes: probes,
        speech_specs: Importer.lock_speech(scripts))
    end
  end
end
