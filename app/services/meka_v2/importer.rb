module MekaV2
  class Importer
    LOCKS = { "status" => "draft", "approved" => false, "training_allowed" => false, "publication_allowed" => false,
      "media_available" => false, "review_levels" => { "pedagogy_and_language" => "pending" } }.freeze
    ENGINES = { "MATH" => "math_declarative", "READ" => "read_material", "CT" => "ct_context" }.freeze

    def self.lock_speech(rows)
      rows.map { |s| s.merge("media_available" => false, "transcript_visible" => false) }
    end

    def initialize(subject: nil, grade: nil, lot: nil)
      @subjects = subject.present? ? [subject.upcase] : Sources::NAMES.keys
      @grade, @lot = grade.presence&.upcase, lot.presence&.downcase
    end

    def run!(preflight: false)
      raise ArgumentError, "Classe inconnue" if @grade && !Sources::GRADES.include?(@grade)
      raise ArgumentError, "Matière inconnue" unless (@subjects - Sources::NAMES.keys).empty?
      raise "Base hors périmètre" unless Rails.env.local? && ApplicationRecord.connection.current_database == "meka_v2_#{Rails.env}"
      raise ArgumentError, "Lot réservé aux mathématiques" if release_codes && (@subjects != ["MATH"] || @grade != "CI")
      @subjects.each { |subject| Sources.verify!(subject, grade: @grade) }
      Sources.verify_file(Sources::ROOT.parent.join("etape_0/SHA256SUMS"),
        "03c87140da0ea0ac2758be97b910374f8966efa8da201bcc0cef2c4e1299b8d8")
      @waves = math_waves if @subjects.include?("MATH")
      plan = @subjects.to_h { |s| [s, plan_for(s)] }.reject { |_, jobs| jobs.empty? }
      raise ArgumentError, "Aucun lot scellé pour ce filtre" if plan.empty?
      if release_codes && plan.fetch("MATH").map { |dir, _| dir.basename.to_s }.sort != release_codes
        raise "Périmètre incomplet · #{@lot.upcase}"
      end
      return plan.transform_values { |entries| entries.map { |folder, _| folder.basename.to_s } } if preflight

      ApplicationRecord.transaction(requires_new: true) do
        ApplicationRecord.connection.execute("SELECT pg_advisory_xact_lock(20261221)")
        @admin = User.find_by!(role: "admin", active: true)
        levels = @grade ? Sources::GRADES.take(Sources::GRADES.index(@grade) + 1) : Sources::GRADES
        @grades = Bootstrap.grades!(levels | GradeLevel.pluck(:code))
        @trees = plan.keys.to_h { |s| [s, import_tree(s)] }
        @banks = plan.keys.to_h { |s| [s, Banks.new(s, @grades).import!] }
        units = CurriculumUnit.where(curriculum_tree_id: @trees.values.map(&:id)).index_by(&:code)
        receipts = ImportBatch.where(subject: plan.keys).index_by(&:bundle_name)
        evidence = nil
        plan.each do |subject, jobs|
          jobs.each do |folder, lot|
            unit = units.fetch(folder.basename.to_s)
            if (receipt = receipts["#{subject}/#{lot}/#{unit.code}"])
              stamp = Sources.stamp(subject, unit.code)
              pins = [stamp]
              pins << Sources::LEGACY_CI_PINS.fetch(subject) if unit.grade_level.code == "CI"
              raise "Reçu incompatible · #{unit.code}" unless receipt.status == "completed" &&
                pins.include?(receipt.manifest_sha256) && receipt.subject == subject &&
                unit.lessons.count == 1 && unit.exercises.count == 6 &&
                unit.error_families.count == receipt.counts.fetch("error_families")
              verify_receipt!(receipt, folder)
              receipt.update!(manifest_sha256: stamp) if receipt.manifest_sha256 != stamp
              if release_codes
                signature = Meka::Exercise.digest(linked_banks(unit, lot).map(&:content_sha256))
                raise "Banques locales modifiées" unless signature == receipt.variable_bank_sha256
              end
              unit.exercises.each do |item|
                seed = item.template_defaults["reference_seed"]
                raise "Graine invalide · #{item.code}" unless seed.is_a?(Integer) && seed >= 0
                next if item.status == "draft" && item.review_levels == Exercise.column_defaults.fetch("review_levels") &&
                  !item.training_allowed && !item.publication_allowed

                evidence ||= ReviewEvidence.new
                CatalogueReview.verify!(item, evidence.entries[item.code])
              end
              if subject == "READ"
                ReadingScenes.backfill!(unit, folder) if unit.grade_level.code == "CI"
                ReadingStimuli.backfill!(unit, folder)
              end
            else
              raise "Brouillon sans reçu · #{unit.code}" if unit.lessons.exists? || unit.exercises.exists?
              materialize(unit, folder, lot)
            end
          end
        end
        plan.each_key { |subject| Sources.verify!(subject, grade: @grade) }
      end
    end

    private

    def release_codes = Sources::MATH_RELEASES[@lot&.upcase]

    def math_waves
      waves = Hash.new { |index, code| index[code] = [] }
      folders = @grade ? [Sources.catalogue("MATH", @grade)] : Sources.catalogues("MATH")
      folders.each do |folder|
        paths = Sources.members(folder).keys.grep(%r{\Awaves/[^/]+/(?:wave|coverage)\.json\z})
        paths.group_by { |path| File.dirname(path) }.sort.each do |_, files|
          path = files.find { |name| name.end_with?("/wave.json") } || files.sole
          wave = Sources.json(folder.join(path))
          ids = wave["unit_ids"] || wave.fetch("units").map { |row| row.fetch("unit_id") }
          lot = wave["wave_id"] || wave.fetch("id")
          ids.each { |code| waves[code] << lot }
        end
      end
      waves
    end

    def plan_for(subject)
      Sources.unit_folders(subject, grade: @grade).filter_map do |folder|
        code = folder.basename.to_s
        next if release_codes && !release_codes.include?(code)

        lots = case subject
        when "MATH" then @waves.fetch(code)
        when "READ" then [Sources.json(folder.join("templates.json")).fetch("lot")]
        when "CT"
          grade = code.split("-")[1]
          lot = if grade != "CI"
            grade == "CP2" ? "CP2-V2" : "CE1-CM2-V2"
          elsif Sources::CT_CORRECTED.include?(code)
            "CI-V2.1"
          else
            code == "CT-CI-I01" ? "CI-V2-1A" : "CI-V2-1B"
          end
          [lot]
        end
        [folder, lots.last] if release_codes || !@lot || ([code] + lots).any? { |key| key.downcase == @lot }
      end
    end

    def import_tree(subject)
      name = Sources::NAMES.fetch(subject)
      folder = Sources.tree(subject)
      catalog = Sources.json(folder.join("notions_#{name}.json"))
      nodes = catalog.fetch("units")
      mini = Sources.json(folder.join("tree_#{name}.json")).fetch("units")
      raise "Arbre incohérent" unless catalog.fetch("tree_sha256") == Sources::TREES[subject] &&
        nodes.map { |u| u.slice("id", "grade", "subject", "prerequisite_ids") }.sort_by { |u| u["id"] } == mini.sort_by { |u| u["id"] }
      raise "Arbre incomplet" unless nodes.pluck("id").to_set == Sources.unit_folders(subject).map { |f| f.basename.to_s }.to_set
      nodes = nodes.select { |node| @grades.key?(node.fetch("grade")) }
      ids = nodes.pluck("id").to_set
      metadata = catalog.slice("schema", "subject", "domains", "mastery_levels", "status_labels", "relation_labels", "channel_labels")
      metadata["grades"] = @grades.keys
      if subject == "CT"
        metadata["math_bridge_review"] = catalog.fetch("math_bridge_review").select do |entry|
          %w[unit_id math_id].all? { |key| @grades.key?(entry.fetch(key).split("-")[1]) }
        end
      end
      tree = CurriculumTree.find_or_create_by!(tree_sha256: Sources::TREES[subject]) do |row|
        row.assign_attributes(subject: subject, version_label: "2A.1", registry_sha256: catalog.fetch("registry_sha256"),
          status: "active", metadata: metadata)
      end
      tree.update!(metadata: metadata) if tree.metadata != metadata
      units = tree.curriculum_units.index_by(&:code)
      nodes.each do |node|
        code = node.fetch("id")
        bridges = node.fetch("planned_bridges", []).select do |bridge|
          target = bridge["target_unit_id"]
          target.blank? || @grades.key?(target.split("-")[1])
        end
        if (unit = units[code])
          unit.update!(blocks_access: false, planned_bridges: bridges)
          next
        end
        attrs = node.slice(*%w[subject domain title objective target_mastery_level entry_rationale scope_note
          country_grades placement_basis placement_flags planned_bridges])
        optional = node.fetch("status") == "international_enrichment"
        policy = node["channel"] || { "mode" => subject == "MATH" ? "math" : "critical_thinking",
          "response_channels" => %w[keyboard click touch], "microphone_required" => false }
        units[code] = tree.curriculum_units.create!(attrs.merge(code: code, grade_level: @grades.fetch(node.fetch("grade")),
          status: "draft", optional: optional, blocks_access: false, planned_bridges: bridges,
          channel_policy: policy.merge("media_available" => false),
          metadata: node.except(*attrs.keys, "status").merge(LOCKS).merge("curriculum_status" => node["status"])))
      end
      existing = tree.unit_relations.pluck(:source_unit_id, :target_unit_id).to_set
      nodes.each do |node|
        source = units.fetch(node["id"])
        %w[prerequisite recommended related].each do |type|
          node.fetch("#{type}_ids").each_with_index do |id, index|
            next unless ids.include?(id)
            target = units.fetch(id)
            next if existing.include?([source.id, target.id])
            tree.unit_relations.create!(source_unit: source, target_unit: target, relation_type: type,
              reason: node.dig("prerequisite_reasons", id), position: index)
          end
        end
      end
      tree
    end

    def verify_receipt!(receipt, folder)
      raise "Reçu de lot incohérent" unless receipt.tree_sha256 == Sources::TREES.fetch(receipt.subject) &&
        receipt.counts.fetch("exercises") == 6 && receipt.counts.fetch("error_families") == Sources.json(folder.join("pedagogy.json")).fetch("error_families").size
      { "templates" => :template_batch_sha256, "pedagogy" => :pedagogy_sha256,
        "autonomy" => :autonomy_sha256, "v2_batch" => :v2_batch_sha256 }.each do |file, field|
        Sources.verify_file(folder.join("#{file}.json"), receipt.public_send(field))
      end
    end

    def materialize(unit, folder, lot)
      data = project(unit, folder, lot)
      unit.update!(data.unit) if data.unit.any?
      lesson = unit.lessons.create!(data.lesson)
      data.errors.each { |row| unit.error_families.create!(row) }
      group = LineageGroup.create!(data.group)
      data.exercises.each do |attrs|
        lesson.exercises.create!(attrs.merge(curriculum_unit: unit, lineage_group: group))
      end
      ImportBatch.create!(data.batch.merge(imported_at: Time.current, imported_by: @admin))
    end

    def linked_banks(unit, lot)
      @banks.fetch(unit.subject).select do |bank|
        case unit.subject
        when "MATH" then true
        when "CT" then true
        when "READ"
          prefix = lot.delete_prefix("2C-").tr(".-", "_").downcase
          bank.constraints["source"].start_with?("shared/#{prefix}/") || bank.code == "READ-LEXICON"
        end
      end
    end

    public

    Projection = Data.define(:unit, :lesson, :errors, :group, :exercises, :batch)

    # Compile once for both a fresh import and a versioned update. Does not save
    # records, build associations or infer approval from any catalogue file.
    def project(unit, folder, lot, version: Sources.sealed_version(lot, unit.code),
                stamp: Sources.stamp(unit.subject, unit.code))
      @banks ||= {}
      @banks[unit.subject] ||= VariableBank.where(subject: unit.subject).order(:code).to_a
      subject, tree, code = unit.subject, unit.curriculum_tree, unit.code
      pedagogy, autonomy, batch, templates, variants, review = %w[pedagogy autonomy v2_batch templates variants review].map do |name|
        Sources.json(folder.join("#{name}.json"))
      end
      raise "Lot incompatible · #{code}" unless pedagogy.fetch("tree_revision") == tree.tree_sha256 &&
        templates["unit_id"] == autonomy["unit_id"] && autonomy["unit_id"] == code &&
        [pedagogy, batch, templates].all? { |d| d["role"] == "LEARNING" } &&
        [batch, autonomy].all? { |d| d["training_allowed"] == false && d["publication_allowed"] == false }
      course_path = folder.join("course.json")
      course = Sources.json(course_path) if unit.grade_level.code != "CI" && subject != "READ"
      attributes = {}
      if (objective = CatalogueEditions.objective(code, version))
        attributes[:objective] = objective
      end
      if subject == "READ"
        policy = autonomy.slice("mode", "screen_scope", "oral_validation", "oral_mastery_from_selection",
          "screen_success_counts_towards_oral_mastery", "screen_validates_oral_target", "automated_credit",
          "requires_local_review", "skip_available", "recommended_gate", "human_observation")
        attributes[:channel_policy] = unit.channel_policy.merge(policy)
      elsif review["optional"] || review["skippable"]
        attributes[:optional] = true
      end
      lesson, errors = lesson_attributes(pedagogy, autonomy, course, version)
      group = { code: batch.fetch("lineage_group_id"), kind: "original_family",
        role: "LEARNING", source_refs: pedagogy.fetch("provenance") }
      banks = linked_banks(unit, lot)
      inputs = Sources.json(folder.join("reference_inputs.json")) unless subject == "READ"
      # Quantity pairs are projected from the exact finite template domain.
      # Keep this editor aid out of the public illustration and the resolver.
      if subject == "MATH" && autonomy.dig("support_layout", "matching")
        editor_pairs = Sources.json(Sources.catalogue("MATH").join("matching_audit.json")).fetch("editor_pairs")
      end
      records = Document.compile(batch)
      links = pedagogy.fetch("exercises").index_by { |e| e.fetch("exercise_id") }
      seeds = (variants["models"] || variants.fetch("variants")).index_by { |v| v["reference_id"] }
      raise "Références incohérentes" unless records.keys.sort == links.keys.sort && records.size == 6
      sequence = CatalogueEditions.published_order(code, version, templates.fetch("templates"))
      exercises = templates.fetch("templates").each_with_index.map do |model, index|
        key = model.fetch("reference_id")
        link = links.fetch(key)
        original = seeds.fetch(key)
        raise "Révision source incohérente" unless link.fetch("revision") == original.fetch("reference_revision")
        params, pair, analogue = case subject
        when "READ"
          ref = review.fetch("references").find { |r| r["reference_id"] == key }
          [ref.fetch("parameters"), key, ref.fetch("analogue_seed")]
        when "MATH", "CT"
          values = subject == "MATH" ? inputs.fetch(key) :
            inputs.fetch("references").find { |r| r["reference_id"] == key }.fetch("bindings")
          task = review.fetch("tasks").find { |r| r["exercise_id"] == key }
          twin = task.fetch("paired_id")
          [values, [key, twin].min, nil]
        end
        defaults = { "reference_seed" => original.fetch("reference_seed"), "reference_inputs" => params,
          "variable_bank_codes" => banks.map(&:code), "analogue_seed" => analogue }.compact
        defaults["editor_pairs"] = editor_pairs.fetch(key) if editor_pairs && model.fetch("constraints").any?
        payload = records.fetch(key)
        raise "Mauvaise compétence" unless payload["unit"] == code
        probes = Grading.validate_probes(payload, link.fetch("probes"))
        scripts = speech(autonomy, payload)
        sheets = if subject == "READ"
          ReadingScenes.build(payload, ref["scenes"], defaults.fetch("variable_bank_codes"), scripts) if unit.grade_level.code == "CI"
        else
          pedagogy.fetch("vision", []).filter_map do |sheet|
            blocks = sheet["blocks"].select { |block| block["exercise_id"] == key }
            sheet.merge("blocks" => blocks) if blocks.any?
          end
        end
        provenance = link.slice("provenance_id", "error_family_ids", "revision").merge("lot" => lot, "approved" => false, "media_available" => false)
        provenance["catalogue_position"] = index + 1 if sequence
        if unit.grade_level.code != "CI"
          case subject
          when "MATH" then provenance["sealed_reader_route"] = "#{code}/tasks/#{index + 1}/1"
          when "CT" then provenance["sealed_reader_route"] = task.fetch("blind_id")
          when "READ" then provenance["blind_id"] = ref.fetch("blind_id")
          end
        end
        { code: key, role: "LEARNING", version_number: version,
          pair_code: pair, template_code: key, template_engine: ENGINES.fetch(subject), template_defaults: defaults,
          template_payload: model.merge("schema" => templates.fetch("schema")), payload: payload,
          revision: Meka::Exercise.digest(payload), channels: link.fetch("channels"), probes: probes,
          tags: ([subject, batch["grade"], lot, unit.domain, model["family"]] + payload.dig("interaction","fields").pluck("type")).uniq,
          overrides: pedagogy["overrides"].select { |o| o["exercise_id"] == key }, vision_sheet: sheets.presence,
          speech_specs: scripts,
          provenance: provenance }
      end
      raise "Modèles incomplets" unless exercises.pluck(:code).sort == records.keys.sort
      receipt = { bundle_name: "#{subject}/#{lot}/#{code}", subject: subject, role: "LEARNING", tree_sha256: tree.tree_sha256,
        registry_sha256: tree.registry_sha256, manifest_sha256: stamp,
        variable_bank_sha256: Meka::Exercise.digest(banks.map(&:content_sha256)),
        counts: { units: 1, lessons: 1, error_families: errors.size, lineage_groups: 1,
          exercises: records.size, templates: templates["templates"].size, banks: banks.size,
          speech_specs: exercises.sum { |e| e.fetch(:speech_specs).size } },
        pedagogy_sha256: Sources.sha(folder.join("pedagogy.json")), autonomy_sha256: Sources.sha(folder.join("autonomy.json")),
        template_batch_sha256: Sources.sha(folder.join("templates.json")), v2_batch_sha256: Sources.sha(folder.join("v2_batch.json")) }
      Projection.new(attributes, lesson, errors, group, exercises, receipt)
    end

    private

    def lesson_attributes(pedagogy, autonomy, native_course, version)
      course = pedagogy.fetch("lessons").sole
      presentation = Meka::LegacyVocabulary.normalize("lesson", course)
      method = course.fetch("classroom_method")
      scripts = autonomy["scripts"] || autonomy.fetch("speech_passages")
      scripts = scripts.fetch("course") if scripts.is_a?(Hash)
      roles = autonomy["course_cards"] ? %w[course course_voice visual visual_action term meaning example example_step example_result step_prompt step_result notebook] : %w[course]
      scripts = scripts.select { |s| s["roles"].nil? || s["roles"].intersect?(roles) }
      contract = autonomy.merge(LOCKS)
      contract["native_course"] = native_course if native_course
      lesson = { code: course.fetch("id"), version_number: version, classroom_method: method.fetch("moves").join("\n"),
        representations: presentation.fetch("representations"), progressive_steps: presentation.fetch("progressive_steps"),
        worked_examples: course.fetch("worked_examples"), common_difficulties: course.fetch("common_difficulties"),
        notebook_photo: course["notebook_photo"], autonomy_contract: contract,
        speech_scripts: scripts.map { |s| s.merge("media_available" => false) },
        provenance: { sources: pedagogy["provenance"], method: method, unit: pedagogy.fetch("units").sole },
        content_sha256: Meka::Exercise.digest([course, autonomy]) }
      strategies = pedagogy.fetch("strategies").group_by { |s| s["error_family_id"] }
      errors = pedagogy.fetch("error_families").map do |family|
        id = family.fetch("id")
        family.slice("origin", "action", "pattern", "applies_when", "evidence_sha256")
          .merge(code: id, strategy: strategies[id]&.sole, provenance: family.except("pattern"))
      end
      [lesson, errors]
    end

    def speech(autonomy, payload)
      key = payload["code"]
      rows = if autonomy["bindings"]
        link = autonomy["bindings"].find { |b| b["id"] == key }
        ids = [link["script_id"], *link.fetch("field_script_ids", {}).values]
        ReadingStimuli.resolve(link.fetch("stimuli"), autonomy) + autonomy["scripts"].select { |s| ids.include?(s["id"]) }
      elsif autonomy["speech_passages"].is_a?(Hash)
        autonomy["speech_passages"].fetch("exercises").fetch(key)
      else
        step = payload["steps"].first
        texts = [step["scene"], step["prompt"], "#{step['scene']} #{step['prompt']}"]
        digests = texts.compact.map { |text| Digest::SHA256.hexdigest(text)[0, 20] }
        autonomy["speech_passages"].select { |s| (s.fetch("source_digests") & digests).any? }
      end
      self.class.lock_speech(rows)
    end
  end
end
