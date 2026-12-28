module MekaV2
  class Editor
    def self.apply!(record, edit, stamp: nil)
      ApplicationRecord.transaction(requires_new: true) do
        ApplicationRecord.connection.execute("SELECT pg_advisory_xact_lock(20261221)")
        record.lock! if record.persisted?
        if stamp && record.updated_at.iso8601(6) != stamp
          raise ArgumentError, "La fiche a changé. Rechargez-la avant de poursuivre."
        end
        editor = new
        case record
        when Exercise then editor.regenerate!([record], record.code => edit)
        when LexicalEntry then editor.lexicon!(record, edit)
        when VariableBank then editor.bank!(record, edit)
        else raise ArgumentError, "Édition non autorisée"
        end
      end
    end

    def regenerate!(exercises, changes)
      changes.each_value do |edit|
        raise ArgumentError, "Choisir une graine ou des paramètres" unless edit.is_a?(Hash) &&
          (edit.keys == ["reference_seed"] && edit["reference_seed"].is_a?(Integer) ||
           edit.keys == ["reference_inputs"] && edit["reference_inputs"].is_a?(Hash))
      end
      raise ArgumentError, "Fiche verrouillée" unless exercises.all? do |e|
        %w[draft reviewed approved].include?(e.status) && !e.publication_allowed && e.role == "LEARNING" &&
          (!e.training_allowed || TrainingPolicy.authorized?(e))
      end
      Resolver.call(exercises, changes)
      exercises.each do |exercise|
        next unless exercise.changed?
        exercise.save!
      end
    end

    def lexicon!(word, edit)
      if word.new_record?
        subject = edit.fetch("subject")
        raise ArgumentError, "Matière invalide" unless %w[MATH CT].include?(subject)
        word.subject_scopes = [subject]
        word.category = edit.fetch("category")
        token = edit.fetch("singular").parameterize(separator: "_")
        raise ArgumentError, "Identifiant lexical invalide" unless token.match?(/\A[a-z_]+\z/)
        word.metadata = { subject => { "id" => token, "position" => LexicalEntry.count + 100 } }
      end
      word.assign_attributes(edit.slice("singular", "plural", "gender", "onset"))
      word.plural = nil if word.plural.blank?
      word.save!
      word.subject_scopes.each do |subject|
        bank = VariableBank.find_by!(code: "#{subject}-LEXICON")
        group = linked(bank)
        entries = Resolver.new(subject, group).words
        bank.update!(entries: bank.entries.merge("entries" => entries), version_number: bank.version_number + 1)
        regenerate!(group, {})
      end
    end

    def bank!(bank, edit)
      group = linked(bank)
      raise ArgumentError, "Banque sans modèle actif" if group.empty?
      if edit.keys == ["entries"]
        data = edit["entries"]
        raise ArgumentError, "Contexte invalide" unless bank.kind == "ct_contexts" && data.is_a?(Hash) &&
          data.except("contexts") == bank.entries.except("contexts") && data["contexts"].is_a?(Hash)
        bank.entries["contexts"].each do |family, contexts|
          rows = data["contexts"].fetch(family)
          raise ArgumentError, "Structure du contexte modifiée" unless rows.is_a?(Array) && rows.size == contexts.size
          unless rows.first(6).tally == contexts.first(6).tally && rows.drop(6) == contexts.drop(6)
            raise ArgumentError, "Réordonnez les six contextes validés de la famille sans changer les textes."
          end
        end
        raise ArgumentError unless data["contexts"].keys.sort == bank.entries["contexts"].keys.sort
        bank.entries = data
        changes = {}
      else
        changes = edit.fetch("defaults")
        raise ArgumentError, "Référence hors banque" unless changes.is_a?(Hash) && changes.any? &&
          (changes.keys - group.map(&:code)).empty?
        group.select! { |e| changes.key?(e.code) }
        bank.defaults = bank.defaults.merge(changes)
      end
      bank.version_number += 1
      bank.save!
      regenerate!(group, changes)
    end

    private

    def linked(bank)
      Exercise.joins(curriculum_unit: :grade_level).preload(:curriculum_unit)
        .where(grade_levels: { code: "CI" }).where("template_defaults @> ?::jsonb",
        { variable_bank_codes: [bank.code] }.to_json).order(:id).to_a
    end
  end
end
