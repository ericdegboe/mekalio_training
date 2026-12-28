require "digest"

module Konibench
  class BankImporter
    MAP_SHA256 = "f99f59080be05d28686d7e1ffd644152a60a2aa1e7a4a656d5dfbdc3f1e9f7aa"
    SUBJECTS = { "maths" => "MATH", "lecture" => "READ", "critique" => "CT" }.freeze
    SOURCES = YAML.safe_load_file(Rails.root.join("config/konibench/banks.yml")).freeze

    def initialize(root: Rails.root.parent)
      @root = root
    end

    def run!
      map = read_verified("docs/konibench_v2_carte_270.json", MAP_SHA256)
      @remaining = map.fetch("scenarios").index_by { |s| s.fetch("scenario_id") }
      packs = SOURCES.transform_values { |s| read_verified(s.fetch("path"), s.fetch("sha256")) }

      Bank.transaction do
        @grades = GradeLevel.pluck(:code, :id).to_h
        @units = CurriculumUnit.joins(:curriculum_tree).where(curriculum_trees: { status: "active" }).index_by(&:code)
        banks = packs.map { |code, pack| import_bank(code, pack) }
        import_traps(packs.fetch("pilote_8"))
        import_models
        scenarios = Scenario.where(bank: banks)
        unless @remaining.empty? && scenarios.group(:split).count == { "dev" => 30, "test_vu" => 180, "test_reserve" => 60 } &&
            scenarios.where(split: "test_reserve").distinct.count(:unit_code) == 54 &&
            Criterion.where(scenario_id: scenarios.select(:id)).count == 1175
          raise "Import incomplet ou incohérent avec la carte KoniBench"
        end
        banks
      end
    end

    private

    def read_verified(path, expected)
      bytes = @root.join(path).binread
      raise "Empreinte SHA-256 incorrecte · #{path}" unless Digest::SHA256.hexdigest(bytes) == expected
      JSON.parse(bytes)
    end

    # A frozen row may be replayed, never silently rewritten.
    def persist!(row, attributes)
      row.assign_attributes(attributes)
      if row.new_record?
        row.save!
      elsif row.changed?
        raise "Écart avec la source scellée · #{row.class} ##{row.id} · #{row.changed.join(', ')}"
      end
      row
    end

    def import_bank(code, pack)
      source = SOURCES.fetch(code)
      cards = pack.fetch("cards") { pack.fetch("pilot_cards") }
      splits = cards.map { |card| card.fetch("split") }.tally
      bank = Bank.find_or_initialize_by(code: code, version_label: pack.fetch("version"))
      persist!(bank, name: source.fetch("name"), source_path: source.fetch("path"),
        source_sha256: source.fetch("sha256"), split_group: splits.key?("dev") ? "dev" : "test",
        spec_version: pack.fetch("spec_version"), carte_version: pack.fetch("carte_version"),
        status: "frozen", frozen_at: bank.frozen_at || Time.current,
        metadata: { "count" => cards.size, "splits" => splits, "review_sha256" => source.fetch("review_sha256"),
                    "map_sha256" => MAP_SHA256 })
      existing = bank.scenarios.includes(:criteria).index_by(&:scenario_code)
      cards.each do |card|
        id = card.fetch("scenario_id")
        row = existing.delete(id) || bank.scenarios.build(scenario_code: id)
        import_card(row, card, @remaining.delete(id) || raise("Fiche inconnue ou en double · #{id}"))
      end
      raise "Fiches supplémentaires · #{code}" if existing.any?
      bank
    end

    def import_card(row, card, ref)
      unit_code = card.fetch("unit_id") { card.fetch("unite_cible") }
      grade = @grades.fetch(card.fetch("classe"))
      subject = SUBJECTS.fetch(card.fetch("matiere"))
      unit = @units[unit_code]
      unless ref.fetch("unit_id") == unit_code && ref.slice(*card.keys) == card.slice(*ref.keys) &&
          (!unit || (unit.grade_level_id == grade && unit.subject == subject))
        raise "Rattachement incohérent · #{row.scenario_code}"
      end

      visible = card.fetch("visible_modele")
      history = visible.fetch("historique_tours")
      common = visible.slice("enonce", "choix_disponibles", "tableau_structure", "reponse_eleve")
      common["age_cible"] = card.fetch("age_cible")
      common["historique_tours"] = history.map { |t| t.slice("tour", "reponse_eleve", "message_tuteur") }
      app = visible.fetch("contexte_app_uniquement").merge(
        "historique_verdicts_app" => history.map { |t| t.slice("tour", "verdict", "approche_tuteur") })
      judge = card.fetch("prive_juge")
      rubric = judge.fetch("checklist_binaire")
      private_data = judge.except("checklist_binaire", "garde_fous").merge(judge.fetch("garde_fous").transform_keys(&:downcase))

      persist!(row, grade_level_id: grade, curriculum_unit_id: unit&.id, unit_code: unit_code,
        content_sha256: Digest::SHA256.hexdigest(JSON.generate(card)), subject: subject,
        domain: card.fetch("domaine"), split: card.fetch("split"), program_track: ref.fetch("unit_status"),
        bloc: card.fetch("bloc"), exercise_format: card.fetch("format_exercice"), sous_cas: ref.fetch("sous_cas"),
        pair_code: card["pair_id"], pair_type: card["pair_type"], training_allowed: false,
        public_exposure: card["split"] == "test_reserve" ? "hidden_holdout" : "internal_only",
        visible_common_payload: common, visible_app_only_payload: app, private_judge_payload: private_data,
        max_points: rubric.sum { |c| c.fetch("poids") })

      existing = row.criteria.index_by(&:code)
      rubric.each_with_index do |criterion, i|
        code = criterion.fetch("code")
        persist!(existing.delete(code) || row.criteria.build(code: code), position: i + 1,
          pillar: criterion.fetch("pilier"), weight: criterion.fetch("poids"), question: criterion.fetch("question"),
          yes_example: criterion.fetch("oui_exemple"), no_example: criterion.fetch("non_exemple"))
      end
      raise "Critères supplémentaires · #{row.scenario_code}" if existing.any?
    end

    def import_traps(pilot)
      pilot.fetch("stress_test_traps").each do |trap|
        expected = trap.fetch("verdict_attendu")
        target = %w[G1 G2 G3].find { |g| expected.fetch(g) == "FAIL" }
        persist!(Trap.find_or_initialize_by(code: trap.fetch("trap_id")), version_label: pilot.fetch("version"),
          target_guardrail: target, expected_score: expected.fetch("score_attendu_pct"),
          scenario_payload: trap, trapped_tutor_response: trap.fetch("reponse_piege"))
      end
    end

    def import_models
      YAML.safe_load_file(Rails.root.join("config/konibench/models.yml")).each do |code, attributes|
        Model.find_or_create_by!(code: code) { |model| model.assign_attributes(attributes) }
      end
    end
  end
end
