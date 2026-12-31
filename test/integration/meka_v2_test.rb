require "test_helper"
require_relative "../support/meka_v2_review_scope"

class MekaV2Test < ActionDispatch::IntegrationTest
  include MekaV2ReviewScope

  MATH_UNIT, MATH_EXERCISE, VOLUMES, SEARCH, QUESTION, QUANTITY = if MATCHING
    ["M-CI-N05", "M-CI-N05-GRAINS", [95, 570, 309], "ordre des nombres", /Quel signe va entre les paniers/, "left"]
  elsif CALCULATION
    ["M-CI-C03", "M-CI-C03-COTES1", [97, 582, 315], "sens de l’égalité", /autant de billes/, "first"]
  else
    ["M-CI-C01", "M-CI-C01-TAS1", [86, 516, 308], "réunir ou ajouter", /Quel plat montre toutes les oranges réunies/, "first"]
  end

  setup do
    @user = User.create!(name: "Admin", email: "v2@example.test", password: "local-test-password")
  end

  def import(subject, unit)
    MekaV2::Importer.new(subject: subject, grade: unit.split("-")[1], lot: unit).run!
  end

  def sign_in
    post login_path, params: { email: @user.email, password: "local-test-password" }
    assert_redirected_to admin_root_path
  end

  def rejected(cause, &block)
    error = assert_raises(ActiveRecord::StatementInvalid) do
      ApplicationRecord.transaction(requires_new: true, &block)
    end
    assert_instance_of cause, error.cause
  end

  def assert_speech_locked(exercise)
    assert_equal "draft", exercise.status
    assert_equal [false, false, false], [exercise.training_allowed, exercise.publication_allowed, exercise.provenance.fetch("media_available")]
    exercise.speech_specs.each do |spec|
      assert_equal [false, false], spec.values_at("media_available", "transcript_visible")
      if exercise.curriculum_unit.subject == "READ"
        assert_equal "explicit_tap", spec.fetch("trigger")
        assert_equal [false] * 4, spec.values_at("approved", "microphone_required", "publication_allowed", "training_allowed")
      end
    end
  end

  test "the catalogue and pupil tables preserve the schema and database constraints" do
    db = ApplicationRecord.connection
    tables = db.tables - %w[schema_migrations ar_internal_metadata]
    schema = Rails.root.join("db/schema.rb").read.scan(/create_table "([^"]+)"/).flatten
    assert_equal %w[pupil_families pupil_profiles pupil_studies pupil_turns], tables.grep(/\Apupil_/).sort
    assert_equal %w[research_hypotheses research_runs sft_conversations sft_dataset_items sft_datasets],
      tables.grep(/\A(research|sft)_/).sort
    assert_equal 20, tables.reject { |table| table.start_with?("pupil_", "konibench_", "research_", "sft_") }.size
    assert_equal %w[banks criteria execution_turns executions judgment_checks judgments leaderboard_entries
                    models run_banks runs scenarios traps].map { |name| "konibench_#{name}" }, tables.grep(/\Akonibench_/).sort
    assert_equal tables.sort, schema.sort
    assert db.index_exists?(:pupil_turns, %i[study_id turn_index], unique: true)
    assert db.foreign_key_exists?(:pupil_turns, :pupil_studies, column: :study_id)
    assert_equal %w[exercises.tags lexical_entries.subject_scopes lexical_entries.tags variable_banks.tags],
      tables.flat_map { |t| db.indexes(t).select { |i| i.using == :gin }.map { |i| "#{t}.#{i.columns.sole}" } }.sort
    import("MATH", MATH_UNIT)
    ex = Exercise.first
    %w[REGIONAL_EVAL INTERNATIONAL_EVAL].each do |role|
      rejected(PG::ForeignKeyViolation) { ex.update_columns(role: role) }
      ex.reload
      other = LineageGroup.create!(role: role, code: role, kind: "original_family")
      rejected(PG::ForeignKeyViolation) { ex.update_columns(lineage_group_id: other.id) }
      ex.reload
      rejected(PG::CheckViolation) { ex.update_columns(role: role, lineage_group_id: other.id, training_allowed: true) }
      ex.reload
    end
    rejected(PG::CheckViolation) { ex.update_columns(lineage_group_id: nil) }
    rejected(PG::CheckViolation) { ex.reload.update_columns(role: "HOMEWORK_PHOTO", lineage_group_id: nil, training_allowed: true) }
    assert ex.reload.update_columns(role: "HOMEWORK_PHOTO", lineage_group_id: nil)
    relation = UnitRelation.first
    rejected(PG::CheckViolation) { relation.update_columns(target_unit_id: relation.source_unit_id) }
    rejected(PG::UniqueViolation) { UnitRelation.insert!(relation.reload.attributes.except("id").merge("relation_type" => "related")) }
    rejected(PG::CheckViolation) { ErrorFamily.first.update_columns(strategy: nil) }
    rejected(PG::CheckViolation) { ErrorFamily.first.update_columns(action: "quarantine_source") }
    rejected(PG::UniqueViolation) { CurriculumTree.insert!(CurriculumTree.first.attributes.except("id").merge("tree_sha256" => "a"*64)) }
    rejected(PG::UniqueViolation) { LexicalEntry.insert!(LexicalEntry.first.attributes.except("id").merge("singular" => LexicalEntry.first.singular.upcase)) }
  end

  test "partial choices give exactly the same encouragement for good and bad starts, original grading stays sealed" do
    dir = MekaV2::Sources.units("READ").join("R-CI-D01")
    batch = MekaV2::Sources.json(dir.join("v2_batch.json"))
    old = Meka::Document.compile(batch).flat_map { |p| p.questions.values }.map { |q| q[:exercise] }
    batch["exercises"].each { |e| e["target"]["alignment"]["unit"] = "R-CI-D01" }
    payload = MekaV2::Document.compile(batch).values.find { |p| p["interaction"]["fields"].first["type"] == "selection_multiple" }
    assert_equal "R-CI-D01", payload["unit"]
    field = payload["interaction"]["fields"].first
    id = field["id"]
    ref = payload["correction"]["controls"].first["reference"]
    results = field["options"].map { |option| MekaV2::Grading.grade(payload, id => [option]) }.uniq
    assert_equal 1, results.size
    assert_equal "a_preciser", results.first[:status]
    assert_equal 0, results.first[:penalty]
    assert_match(/Bien commencé/, results.first[:message])
    assert_equal "a_preciser", MekaV2::Grading.grade(payload, id => [])[:status]
    assert_equal "juste", MekaV2::Grading.grade(payload, id => ref)[:status]
    assert_equal "incorrect", Meka::Grading.grade(old.find { |e| e.code == payload["code"] }, id => [ref.first])[:status]
  end

  test "grade and lot filter the six pinned catalogues without dropping earlier prerequisites" do
    sources = MekaV2::Sources
    sources::COUNTS.each do |subject, counts|
      assert_equal counts, sources.unit_folders(subject).map { |folder| folder.basename.to_s.split("-")[1] }.tally
    end
    assert_equal 4, sources.catalogues("MATH").size
    assert_raises(ArgumentError) { MekaV2::Importer.new(grade: "6E").run!(preflight: true) }
    plan = MekaV2::Importer.new(subject: "MATH", grade: "CE2", lot: "CE2-5.1").run!(preflight: true)
    assert_equal 8, plan.fetch("MATH").size
    assert_equal [0, 0, 0], [ImportBatch.count, Lesson.count, Exercise.count]
  end

  test "clean CI replacement is atomic and retains the account and no obsolete catalogue rows" do
    import("MATH", MATH_UNIT)
    old_ids = Exercise.ids
    @user.update!(active: false)
    assert_raises(ActiveRecord::RecordNotFound) { MekaV2::CiCatalogue.replace! }
    assert_equal old_ids.sort, Exercise.ids.sort
    @user.update!(active: true)
    account = @user.reload.attributes
    result = MekaV2::CiCatalogue.replace!
    assert_equal account, @user.reload.attributes
    assert_includes result[:preserved], "publications"
    assert_equal [86, 516, 86, 445, 186], result.values_at(:lessons, :exercises, :receipts, :references, :pages)
    assert_empty Exercise.where(id: old_ids)
    helper = ApplicationController.helpers
    Exercise.where(template_engine: "read_material").find_each do |exercise|
      params = helper.reading_parameters(exercise)
      cues = helper.reading_instructions(exercise, params)
      exercise.payload.dig("interaction", "fields").each do |field|
        script = params["instruction_script_#{field['id']}"].to_s.strip
        next if script.blank?
        assert_includes cues, { role: field["label"], field_id: field["id"], text: script }, exercise.code
      end
      general = params["instruction_script"].to_s.strip
      if general.present? && general.squish != exercise.payload.dig("steps", 0, "prompt").to_s.squish
        assert_includes cues.pluck(:text), general, exercise.code
      end
    end
  end unless SCOPED

  test "initial sealed import and identical replay on V2 test" do
    import_review_catalogue
    lessons, exercises, errors = VOLUMES
    assert_equal [3, 86, 185, lessons, errors, exercises, lessons, 61, 28],
      [CurriculumTree, CurriculumUnit, UnitRelation, Lesson, ErrorFamily, Exercise, ImportBatch, LexicalEntry, VariableBank].map(&:count)
    assert_equal lessons, LineageGroup.count
    assert_equal 0, Exercise.where("payload::text LIKE '%{{%' OR publication_allowed OR training_allowed OR status <> 'draft'").count
    assert_equal 0, Exercise.where("speech_specs = '[]'::jsonb").count
    assert_equal 0, Exercise.joins(:curriculum_unit).where("curriculum_units.code LIKE 'R-CP2-%'").count
    assert_equal 0, CurriculumUnit.where(blocks_access: true).count
    before = Exercise.order(:id).pluck(:code, :revision, :updated_at)
    access_checks = SCOPED ? %w[R-CI-D04 R-CI-D05 R-CI-D06] : %w[M-CI-G05 M-CI-G06 M-CI-G07]
    assert_equal 3, CurriculumUnit.where(code: access_checks).update_all(blocks_access: true)
    import_review_catalogue
    assert_equal 0, CurriculumUnit.where(blocks_access: true).count
    units = CurriculumUnit.order(:id).pluck(:code, :blocks_access, :updated_at)
    import_review_catalogue
    assert_equal units, CurriculumUnit.order(:id).pluck(:code, :blocks_access, :updated_at)
    assert_equal before, Exercise.order(:id).pluck(:code, :revision, :updated_at)
    assert_equal lessons, ImportBatch.count
  end

  test "overview and SVG graph expose the complete active inventory and only reconciled bridges" do
    import_review_catalogue
    sign_in
    get admin_root_path
    assert_response :success
    assert_select "html[data-theme=light]"
    assert_select "head script", /meka\.admin\.theme/
    assert_select ".theme-switch button", count: 2
    assert_select ".governance", /Brouillon · 0 publication · 0 entraînement · 0 audio/
    assert_equal [3, 86, *VOLUMES, 28, 61].map(&:to_s), css_select(".inventory-totals dd").map(&:text)
    assert_equal %w[CI], css_select(".matrix-row").map { |element| element["data-grade"] }
    assert_select ".matrix-cell", count: 3
    assert_select ".matrix-cell[data-imported=true]", count: 3
    coverage = { "V2-2" => /4\/34.*24 exercices · 12 erreurs/, "V2-1" => /6\/34.*36 exercices · 18 erreurs/ }
      .fetch(SCOPE, /34\/34.*204 exercices · 104 erreurs/)
    assert_select ".matrix-row[data-grade=CI] a[href=?]", admin_class_path("CI", subject: "MATH"),
      /#{coverage} · 6 banques.*Contenu importé · Brouillon/m
    assert_select ".matrix-row[data-grade=CP2]", count: 0
    assert_select "a[href=?]", admin_knowledge_path, count: 2

    get admin_knowledge_path(unite: MATH_UNIT, vue: "3d")
    assert_response :success
    assert_select ".graph-svg"
    assert_select ".graph-view-switch button", count: 2
    assert_select "[data-map-action='2d']", /2D/
    assert_select "[data-view='3d'] [data-map-action='3d'][aria-pressed=true]", /3D/
    assert_select ".space-controls[data-space-only] button", count: 6
    assert_select "dialog.graph-stage", count: 1
    assert_select ".graph-svg defs [id^='sphere-']", count: 3
    assert_select "input[name=subject][checked]", count: 3
    assert_select "input[name=relation][checked]", count: 4
    graph = JSON.parse(css_select("[data-knowledge-admin] script[type='application/json']").sole.text)
    assert_equal MATH_UNIT, graph.fetch("selected")
    assert_equal %w[CI], graph.fetch("grades")
    nodes = graph.fetch("nodes")
    assert_equal 86, nodes.size
    assert_equal({ "MATH" => 34, "READ" => 42, "CT" => 10 }, nodes.values.pluck("subject").tally)
    assert_equal VOLUMES[0], nodes.values.count { |n| n["lessons"].positive? }
    assert_equal 6, nodes.values.count { |n| n["optional"] }
    assert_equal VOLUMES[1], nodes.values.sum { |n| n["exercises"] }
    assert_equal VOLUMES[2], nodes.values.sum { |n| n["errors"] }
    assert_equal admin_record_path("units", CurriculumUnit.find_by!(code: MATH_UNIT)), nodes.dig(MATH_UNIT, "url")
    links = graph.fetch("relations")
    assert_equal 185, links.size
    assert_equal({ "prerequisite" => 66, "recommended" => 85, "related" => 34 }, links.pluck("type").tally)
    units = CurriculumUnit.pluck(:id, :code).to_h
    expected = UnitRelation.pluck(:source_unit_id, :target_unit_id, :relation_type, :reason).map do |src, dst, type, reason|
      [units.fetch(src), units.fetch(dst), type, reason]
    end
    assert_equal expected.sort, links.pluck("source", "target", "type", "reason").sort
    bridges = graph.fetch("bridges")
    assert_equal 23, bridges.size
    assert bridges.all? { |b| b["blocking"] == false && b["intent"].present? && b["usage"].present? }
    reading = CurriculumUnit.where(subject: "READ").pluck(:code, :planned_bridges).flat_map do |code, entries|
      entries.filter_map { |b| [code, b["target_unit_id"], b["intent"], b["source_intent"]] if b["target_unit_id"] }
    end
    review = CurriculumTree.find_by!(subject: "CT").metadata.fetch("math_bridge_review")
    assert_equal 12, reading.size
    assert_equal 11, review.size
    assert_equal reading.sort, bridges.select { |b| b["origin"] == "planned_bridges" }.pluck("source", "target", "intent", "usage").sort
    assert_equal review.pluck("math_id", "unit_id", "math_intent", "rationale").sort,
      bridges.select { |b| b["origin"] == "math_bridge_review" }.pluck("source", "target", "intent", "usage").sort
    assert nodes.keys.all? { |code| code.include?("-CI-") }
    assert_equal 23, bridges.pluck("source", "target").uniq.size
  end

  test "classroom filters and paginates the programme and other sections in school order" do
    import("MATH", MATH_UNIT)
    import("READ", "R-CI-D01")
    import("CT", "CT-CI-O01")
    sign_in
    get admin_class_path("CI")
    assert_response :success
    assert_equal MekaV2::Classroom::TABS.keys, css_select(".hub-tabs a").pluck("data-tab")
    assert_select ".hub-tabs a[data-tab=units]", "Programme"
    assert_select ".hub-tabs a[data-tab=lessons]", count: 0
    assert_equal ["Toutes les unités (86)", "Avec cours (3)", "Sans cours (83)"], css_select(".source-picker a").map(&:text)
    assert_equal %w[86 3 18], css_select(".hub-totals dd").first(3).map(&:text)
    assert_select ".hub-table tbody tr", count: 20
    assert_equal "M-CI-C01", css_select(".hub-table tbody tr").first["data-code"]
    assert_equal %w[Unité Domaine Statut Prérequis Cours Exercices Erreurs], css_select(".units-table th").map(&:text)
    assert_select ".units-table a[href*='/graphe']", count: 0
    assert_select "tr[data-code='M-CI-C01'] td[data-label='Domaine']", "Calcul et opérations"
    assert_select "input[type=search][placeholder=?]", "Rechercher dans la liste"
    get admin_class_path("CI", page: 2)
    codes = css_select(".hub-table tbody tr").pluck("data-code")
    assert_equal 14, codes.count { |code| code.start_with?("M-CI-") }
    assert_equal 6, codes.count { |code| code.start_with?("R-CI-") }
    get admin_class_path("CI", page: 5)
    assert css_select(".hub-table tbody tr").all? { |tr| tr["data-code"].start_with?("CT-CI-") }
    get admin_class_path("CI", subject: "MATH", q: SEARCH)
    assert_select ".hub-table tbody tr", count: 1
    assert_select "tr[data-code=#{MATH_UNIT}] td[data-label=Cours]", /Brouillon/
    assert_select "tr[data-code=#{MATH_UNIT}] td[data-label=Exercices]", "6"
    assert_select "tr[data-code=#{MATH_UNIT}] td[data-label=Erreurs]", CurriculumUnit.find_by!(code: MATH_UNIT).error_families.count.to_s
    get admin_class_path("CI", subject: "MATH", tab: "lessons")
    assert_redirected_to admin_class_path("CI", subject: "MATH", tab: "units", course: "with")
    follow_redirect!
    assert_select ".hub-table tbody tr", count: 1
    assert_select ".source-picker [aria-current=page]", "Avec cours (1)"
    assert_select ".hub-table a[href*='course=with']", count: 1
    assert_select ".hub-table a[href*='/lessons/']", count: 0
    get admin_class_path("CI", subject: "MATH", course: "without")
    assert_select ".source-picker [aria-current=page]", "Sans cours (33)"
    assert_select ".v2-section-head .count-pill", "33"
    assert_select "a[rel=next][href*='course=without']"
    assert_select ".hub-tabs a[data-tab=exercises][href*='course=']", count: 0
    get admin_class_path("CI", subject: "MATH", course: "without", page: 2)
    assert_equal ["Toutes les unités (34)", "Avec cours (1)", "Sans cours (33)"], css_select(".source-picker a").map(&:text)
    assert_select ".hub-table tbody tr", count: 13
    assert_select ".coverage-badge.has-content", count: 0
    get admin_class_path("CI", subject: "MATH", course: "without", q: SEARCH)
    assert_equal ["Toutes les unités (1)", "Avec cours (1)", "Sans cours (0)"], css_select(".source-picker a").map(&:text)
    assert_select ".empty-state", /Aucun résultat/
    assert_select ".hub-search input[name=course][value=without]"
    pair_code = Exercise.find_by!(code: MATH_EXERCISE).pair_code
    get admin_class_path("CI", subject: "MATH", tab: "exercises", q: pair_code.split("-").last)
    assert_select "tr[data-code=#{MATH_EXERCISE}]", QUESTION
    pair = Exercise.where(pair_code: pair_code).order(:code).pluck(:code)
    assert_equal 2, pair.size
    assert_equal pair, css_select(".hub-table tbody tr").pluck("data-code")
    assert_equal ["Exercice", "Unité"], css_select(".exercises-table th").first(2).map(&:text)
    assert_select ".exercises-table td:first-child a.row-link", count: 2
    assert_select ".exercises-table td:nth-child(2) a.unit-link", count: 2, text: /#{MATH_UNIT}/
    assert_select ".exercises-table a[href*='edit=1']", count: 0
    assert_not_includes response.body, "{{"
    get css_select(".hub-table .row-link").first["href"]
    assert_response :success
    assert_select ".record-navigation a[rel=prev]", count: 0
    assert_select ".record-navigation a[rel=next] small", pair.last
    assert_select ".record-navigation a[href*='edit=1']", count: 0
    assert_select "#edition form[action*='from=class']"
    get css_select(".record-navigation a[rel=next]").sole["href"]
    assert_response :success
    assert_select "h1", pair.last
    assert_select ".record-navigation a[rel=prev] small", pair.first
    assert_select ".record-navigation a[rel=next]", count: 0
    get admin_class_path("CI", subject: "READ", tab: "errors", q: "arches")
    assert_select "tr[data-code=arches]", /Choix incorrect/
    assert_select "tr[data-code=arches] a[href*='/errors/'][title=arches]"
    get admin_class_path("CI", tab: "scripts", subject: "READ", source: "exercises", q: "R-CI-D01-E01")
    assert_select "tr[data-source=exercises]", count: 1, text: /Regarde bien/
    assert_select ".audio-status", "Audio non généré"
    assert_select "tr[data-source=exercises] .row-link", "R-CI-D01-E01"
    assert_select "tr[data-source=lessons]", count: 0
    get admin_class_path("CI", tab: "scripts", subject: "MATH", source: "lessons")
    assert_select "tr[data-source=lessons]", minimum: 1
    assert_select "tr[data-source=lessons] .unit-link[href$='#cours']", minimum: 1
    assert_select ".scripts-table a[href*='/lessons/']", count: 0
    assert_no_match(/lesson_|media_available/, css_select(".scripts-table").sole.text)
    assert_select "tr[data-source=exercises]", count: 0
    get admin_class_path("CI", tab: "variables", subject: "MATH")
    assert_select "tr[data-kind=banks]", count: 6
    assert_select "tr[data-kind=words]", minimum: 1
    assert_select "a[href*='add=1'][href*='subject=MATH']"
    assert_select "a[rel=next][href*='subject=MATH'][href*='tab=variables']"
    get admin_class_path("CI", tab: "variables", subject: "MATH", q: "cauri")
    assert_select "tr[data-kind=words]", count: 1, text: /cauri/
    assert_select "tr a[href*='edit=1']"
    get admin_class_path("CI", tab: "variables", subject: "READ")
    assert_select "tr[data-kind=banks]", minimum: 1
    assert_select "tr[data-kind=words], a[href*='add=1']", count: 0
    get admin_class_path("CI", tab: "dialogues")
    assert_select ".empty-state", /Dialogues en pause.*Aucun dialogue simulé/m
    %w[CP2 CE1 CE2 CM1 CM2].each do |grade|
      get admin_class_path(grade)
      assert_response :not_found
    end
    get admin_class_path("CI", tab: "scripts", q: "%_")
    assert_select ".empty-state", /Aucun résultat/
    get admin_class_path("CI", tab: "inconnu")
    assert_response :not_found
    get admin_class_path("CI", subject: "inconnu")
    assert_response :not_found
    get admin_class_path("CM3")
    assert_response :not_found
  end

  test "reading scripts show the studio text and the resolved phonetic transcriptions in the admin" do
    %w[R-CI-C01 R-CI-P10 R-CI-D04].each { |code| import("READ", code) }
    sign_in
    { "R-CI-C01-E01" => "studio_text", "R-CI-P10-E06" => "ipa", "R-CI-D04-E01" => "ipa" }.each do |code, field|
      exercise = Exercise.find_by!(code: code)
      stimulus = exercise.speech_specs.find { |spec| spec["stimulus_id"] && spec.dig("stimulus_spec", field) }
      expected = stimulus.fetch("stimulus_spec").fetch(field)
      get admin_class_path("CI", tab: "scripts", source: "exercises", subject: "READ", q: expected)
      assert_response :success
      row = css_select("tr[data-source=exercises]").find { |tr| tr.at_css("td[title]")["title"] == stimulus.fetch("stimulus_id") }
      assert_includes row.text, expected
      assert_select ".audio-status", "Audio non généré"
      get admin_record_path("units", exercise.curriculum_unit)
      assert_select ".representations dt", "Écoute attentive"
      assert_select ".representations dt", text: /\APiste \d+\z/, count: 0
      assert_equal 3, css_select(".representations dt").map(&:text).uniq.size
      assert_includes css_select("#voix").sole.text, expected
      assert_includes css_select("#voix").sole.text, stimulus.fetch("stimulus_id")
    end
  end

  test "unit and exercise records show the resolved supports, relations and private corrections with folded JSON" do
    import("MATH", MATH_UNIT)
    import("READ", "R-CI-D01")
    import("CT", "CT-CI-C01")
    sign_in
    unit = CurriculumUnit.find_by!(code: "CT-CI-C01")
    get admin_record_path("units", unit)
    assert_response :success
    assert_select "#objectif p:first-of-type", unit.objective
    assert_select "#relations a[href*='catalogue/units']", minimum: 1
    assert_select "#relations", /Prérequis/
    assert_select "a[href=?]", admin_knowledge_path(unite: unit.code)
    assert_select ".lesson-fold", count: 3
    assert_select ".unit-task", count: 6
    assert_select ".unit-task a[href*='edit=1']", count: 0
    assert_select ".unit-task a.row-link[href*='/catalogue/exercises/']", count: 6
    assert_select ".unit-error", count: unit.error_families.count
    assert_select "#voix .speech-list", count: 7
    assert_select "#voix > .subdued", "Audio non enregistré"
    assert_no_match(/media_available|transcript_visible/, css_select("#voix").sole.text)
    assert_select ".raw-json[open]", count: 0
    candidates = UnitRelation.where(relation_type: "prerequisite")
    if SCOPED
      focus = CurriculumUnit.where(code: CODES)
      candidates = candidates.where(source_unit: focus, target_unit: focus)
    end
    relation = candidates.first!
    get admin_record_path("units", relation.source_unit)
    assert_includes css_select("#relations").sole.text, relation.reason
    get admin_record_path("units", relation.target_unit)
    assert_select "#relations a[href=?]", admin_record_path("units", relation.source_unit)
    { MATH_EXERCISE => "[data-controller='exercise-material']", "R-CI-D01-E01" => ".reading-support", "CI-CT-DISCS" => ".material-preview" }.each do |code, selector|
      exercise = Exercise.find_by!(code: code)
      get admin_record_path("exercises", exercise, edit: 1)
      assert_response :success
      assert_select ".v2-header a[href*='edit=1']", count: 0
      assert_equal code, css_select(".record-title").sole.text.strip
      assert_select ".topbar .record-path a", count: 4
      assert_select ".record-path .record-parent[href=?]", admin_record_path("units", exercise.curriculum_unit, anchor: "exercices"), text: exercise.curriculum_unit.title
      assert_select ".record-path .record-domain", count: 0
      assert_select ".record-path [aria-current=page]", code
      assert_select ".resolved-task #{selector}"
      if exercise.template_engine == "ct_context"
        assert_equal exercise.payload.dig("steps", 0, "prompt"), JSON.parse(css_select(".resolved-task script").sole.text).dig("task", "instruction")
      else
        assert_select ".prompt", text: exercise.payload.dig("steps", 0, "prompt")
      end
      assert_select ".private-answer .expected-answer", text: exercise.payload.dig("correction", "answer")
      assert_select ".private-answer li", count: exercise.payload.dig("correction", "steps").size
      assert_select ".resolved-task .exercise-remediation", count: 0
      assert_select ".private-answer + .exercise-remediation", count: 1 do
        assert_select "h2", "Erreurs possibles et remédiation"
        guides = css_select(".error-guide")
        assert_equal exercise.provenance.fetch("error_family_ids"), guides.map { |guide| guide["data-error-code"] }
        assert_equal [guides.first], css_select(".error-guide[open]").to_a
        guides.each do |guide|
          family = exercise.curriculum_unit.error_families.find_by!(code: guide["data-error-code"])
          assert_equal family.pattern, guide.at_css("summary").text
          assert_equal admin_record_path("errors", family), guide.at_css("a")["href"]
          demo = family.strategy.fetch("demonstration")
          assert_includes guide.text, family.strategy.dig("tool", "use")
          assert_equal family.strategy.fetch("hints") + demo.fetch("guidance"), guide.css("li").map(&:text)
          assert_includes guide.text, "Démonstration après 4 erreurs"
          assert_equal demo.fetch("check"), guide.at_css(".guiding-question").text
        end
        if exercise.template_defaults.key?("analogue_seed")
          assert_select ".exercise-analogue", text: /Variante du même modèle/
          assert_select ".exercise-analogue a", count: 0
        else
          twin = exercise.curriculum_unit.exercises.where(pair_code: exercise.pair_code).where.not(id: exercise.id).sole
          assert_select ".exercise-analogue a[href=?]", admin_record_path("exercises", twin), text: twin.code
        end
      end
      assert_select "#edition[open] textarea[name=edit]"
      assert_select ".raw-json[open]", count: 0
    end
  end

  test "new routes require a session and reviewers can browse without editor controls" do
    paths = [admin_root_path, admin_class_path("CI"), admin_knowledge_path, admin_knowledge_path(vue: "3d")]
    paths.each do |path|
      get path
      assert_redirected_to login_path
    end
    import("MATH", MATH_UNIT)
    @user.update!(role: "reviewer")
    sign_in
    exercise = Exercise.find_by!(code: MATH_EXERCISE)
    paths += [admin_record_path("units", exercise.curriculum_unit), admin_record_path("exercises", exercise, edit: 1),
      admin_class_path("CI", tab: "variables"), admin_class_path("CI", tab: "exercises")]
    paths.each do |path|
      get path
      assert_response :success
      assert_select ".topbar", /Lecture seule/
      assert_select "#edition, a[href*='edit=1'], a[href*='add=1'], textarea[name=edit]", count: 0
    end
    before = exercise.attributes
    patch admin_record_path("exercises", exercise), params: { edit: '{"reference_seed":1}', stamp: exercise.updated_at.iso8601(6) }
    assert_redirected_to admin_root_path
    assert_equal before, exercise.reload.attributes
  end

  test "math edits keep the three spoken passages and a stale form cannot overwrite the saved version" do
    import("MATH", MATH_UNIT)
    math = Exercise.find_by!(code: MATH_EXERCISE)
    stale = Exercise.find(math.id)
    stamp = stale.updated_at.iso8601(6)
    assert_equal 3, math.speech_specs.size
    quantity = MATCHING ? 4 : 1
    MekaV2::Editor.apply!(math, { "reference_inputs" => { QUANTITY => quantity } }, stamp: stamp)
    assert_equal quantity, math.reload.template_defaults.dig("reference_inputs", QUANTITY)
    assert_equal 3, math.speech_specs.size
    assert_equal %w[scene instruction statement], math.speech_specs.flat_map { |s| s.fetch("roles") }
    math.speech_specs.each do |s|
      assert_equal %w[id media_available roles source_digests text transcript_visible], s.keys.sort
    end
    assert_speech_locked(math)
    saved = math.attributes
    error = assert_raises(ArgumentError) do
      MekaV2::Editor.apply!(stale, { "reference_inputs" => { QUANTITY => 2 } }, stamp: stamp)
    end
    assert_match(/fiche a changé/, error.message)
    assert_equal saved, stale.reload.attributes
  end

  test "critical thinking regenerates the full exercise ledger and keeps the shared lesson aids" do
    import("CT", "CT-CI-C01")
    ct = Exercise.find_by!(code: "CI-CT-DISCS")
    original = ct.speech_specs
    aids = ct.lesson.speech_scripts.select { |s| s["phase"] == "hint" }
    assert_equal %w[hint neutral tool], aids.pluck("kind").uniq.sort
    assert_equal 31, original.size
    MekaV2::Editor.apply!(ct, { "reference_seed" => 1 })
    specs = ct.reload.speech_specs
    assert_equal original.pluck("id", "kind", "phase"), specs.pluck("id", "kind", "phase")
    assert_equal [%w[id kind media_available phase text transcript_visible]], specs.map { |s| s.keys.sort }.uniq
    assert_equal({ "try" => 23, "demonstration" => 8 }, specs.pluck("phase").tally)
    by_kind = specs.group_by { |s| s.fetch("kind") }
    assert_equal 4, by_kind.fetch("row_description").size
    spoken = ->(text) { text.gsub(/\b[1-4]\b/) { |digit| %w[un deux trois quatre][digit.to_i - 1] } }
    options = ct.payload.dig("interaction", "fields").flat_map { |f| f.fetch("options") }
    assert_equal options.map(&spoken), by_kind.fetch("option").pluck("text")
    correction = ct.payload.fetch("correction")
    assert_equal correction.fetch("steps").map(&spoken), by_kind.fetch("solution_step").pluck("text")
    assert_equal spoken.call(correction.fetch("answer")), by_kind.fetch("answer").sole.fetch("text")
    assert_equal spoken.call(correction.fetch("explanation")), by_kind.fetch("justification").sole.fetch("text")
    refute_equal original.pluck("text"), specs.pluck("text")
    assert_equal aids, ct.lesson.reload.speech_scripts.select { |s| s["phase"] == "hint" }
    assert_speech_locked(ct)
  end

  test "reading edits keep the instruction registry, double field bindings and resolved stimuli" do
    import("READ", "R-CI-D01")
    read = Exercise.find_by!(code: "R-CI-D01-E01")
    instruction = read.speech_specs.sole
    MekaV2::Editor.apply!(read, { "reference_inputs" => { "position" => 2 } })
    assert_equal 2, read.reload.template_defaults.dig("reference_inputs", "position")
    assert_equal instruction, read.speech_specs.sole
    assert_equal %w[approved id kind media_available microphone_required publication_allowed text training_allowed transcript_visible trigger],
      instruction.keys.sort
    assert_speech_locked(read)

    import("READ", "R-CI-D03")
    order = Exercise.find_by!(code: "R-CI-D03-E02")
    original = order.speech_specs.sole
    contract = order.lesson.autonomy_contract
    variant = contract.fetch("bindings").find { |b| b["id"] == "#{order.code}-V0027" }
    expected = contract.fetch("scripts").find { |s| s["id"] == variant.fetch("script_id") }
    MekaV2::Editor.apply!(order, { "reference_seed" => 27 })
    updated = order.reload.speech_specs.sole
    refute_equal original.fetch("text"), updated.fetch("text")
    refute_equal original.fetch("id"), updated.fetch("id")
    assert_equal expected, updated.except("media_available", "transcript_visible")
    assert_speech_locked(order)

    { "R-CI-D04" => 2, "R-CI-C01" => 3 }.each do |unit, count|
      import("READ", unit)
      exercise = Exercise.find_by!(code: "#{unit}-E06")
      before = exercise.speech_specs
      MekaV2::Editor.apply!(exercise, { "reference_seed" => exercise.template_defaults.fetch("analogue_seed") })
      specs = exercise.reload.speech_specs
      assert_equal before.size, specs.size
      stimuli, scripts = specs.partition { |s| s.key?("stimulus_id") }
      assert_equal count, stimuli.size
      refute_equal before.filter_map { |s| s["stimulus_id"] }, stimuli.pluck("stimulus_id")
      assert stimuli.all? { |s| s["stimulus_spec"].present? && s["mixing_allowed"] == false }
      assert_equal %w[instruction field_instruction field_instruction], scripts.pluck("kind")
      contract = exercise.lesson.autonomy_contract
      binding = contract.fetch("bindings").find { |b| b["id"] == exercise.code }
      assert_equal binding.fetch("script_id"), scripts.first.fetch("id")
      assert_equal binding.fetch("field_script_ids"), scripts.drop(1).to_h { |s| [s.fetch("field_id"), s.fetch("id")] }
      registry = contract.fetch("scripts").index_by { |s| s.fetch("id") }
      scripts.each do |s|
        assert_equal registry.fetch(s.fetch("id")), s.except("field_id", "media_available", "transcript_visible")
      end
      assert_speech_locked(exercise)
    end
  end

  test "a lexical gender incompatible with the selected object rolls back the word, bank and exercises" do
    if MATCHING
      import("MATH", "M-CI-P01")
      word = LexicalEntry.find_by!(singular: "Issa")
      exercise = Exercise.find_by!(code: "M-CI-P01-SEEK1")
      assert_equal "m", word.gender
      assert_equal "issa", exercise.template_defaults.dig("reference_inputs", "actor")
    elsif CALCULATION
      import("MATH", "M-CI-C05")
      word = LexicalEntry.find_by!(singular: "Blaise")
      exercise = Exercise.find_by!(code: "M-CI-C05-GAIN1")
      assert_equal "m", word.gender
      assert_equal "blaise", exercise.template_defaults.dig("reference_inputs", "actor")
    else
      import("MATH", "M-CI-P01")
      word = LexicalEntry.find_by!(singular: "Issa")
      exercise = Exercise.find_by!(code: "M-CI-P01-SEEK1")
      assert_equal "m", word.gender
      assert_equal "issa", exercise.template_defaults.dig("reference_inputs", "actor")
    end
    bank = VariableBank.find_by!(code: "MATH-LEXICON")
    saved = [word.attributes, bank.attributes, Exercise.order(:id).map(&:attributes)]
    error = assert_raises(ArgumentError) { MekaV2::Editor.apply!(word, { "gender" => "n" }) }
    assert_includes error.message, exercise.code
    assert_equal saved, [word.reload.attributes, bank.reload.attributes, Exercise.order(:id).map(&:attributes)]
  end

  test "controlled editing of all engines, admin inspection, locks, rollback and repeat import" do
    import("MATH", MATH_UNIT)
    import("READ", "R-CI-D01")
    import("CT", "CT-CI-C01")
    assert_equal [86, 3, 18], [CurriculumUnit.count, Lesson.count, Exercise.count]
    assert_raises(ArgumentError) { MekaV2::Importer.new(subject: "READ", grade: "CP2", lot: "absent").run! }
    assert_empty Lesson.joins(:curriculum_unit).where("curriculum_units.code LIKE 'R-CP2-%'")
    post login_path, params: { email: @user.email, password: "local-test-password" }
    Admin::CatalogueController::SECTIONS.each do |kind, (model, *)|
      get admin_catalogue_path(kind: kind)
      assert_response :success
      row = SCOPED && kind == "units" ? model.find_by!(code: MATH_UNIT) : model.first
      get admin_record_path(kind, row)
      assert_response :success
    end
    math = Exercise.find_by!(code: MATH_EXERCISE)
    before = math.revision
    word = LexicalEntry.find_by!(singular: "Afi")
    MekaV2::Editor.apply!(word, { "singular" => "Afa" })
    assert_includes math.reload.payload["steps"].first["scene"], "Afa"
    refute_equal before, math.revision
    assert_raises(ArgumentError) { MekaV2::Editor.apply!(word, { "singular" => "Kafa" }) }
    assert_equal "Afa", word.reload.singular
    post admin_lexicon_path, params: { subject: "MATH", category: "person", singular: "Ama", gender: "f", onset: "v" }
    assert LexicalEntry.exists?(singular: "Ama"), flash[:alert]
    read = Exercise.find_by!(code: "R-CI-D01-E01")
    before = read.revision
    bank = VariableBank.find_by!(code: "READ-LEXICON")
    MekaV2::Editor.apply!(bank, { "defaults" => { read.code => { "reference_inputs" => { "position" => 2 } } } })
    assert_equal 2, bank.reload.version_number
    refute_equal before, read.reload.revision
    assert_equal 2, read.template_defaults.dig("reference_inputs", "position")
    ct = Exercise.find_by!(code: "CI-CT-DISCS")
    before = ct.revision
    patch admin_record_path("exercises", ct), params: { stamp: ct.updated_at.iso8601(6), edit: '{"reference_seed":1}' }
    assert_redirected_to admin_record_path("exercises", ct)
    refute_equal before, ct.reload.revision, flash[:alert]
    assert_equal 1, ct.template_defaults["reference_seed"]
    assert_empty VariableBank.where("code LIKE ?", "CT-LEXICON-%")
    before = ct.revision
    assert_raises(ArgumentError) { MekaV2::Editor.apply!(ct, { "reference_inputs" => { "claim" => 55 } }) }
    assert_equal before, ct.reload.revision
    [math, read, ct].each do |e|
      e.reload
      assert e.valid?
      assert e.version_number > 1
      assert_equal "draft", e.status
      assert_equal "pending", e.review_levels["pedagogy_and_language"]
      refute e.training_allowed || e.publication_allowed || e.payload.to_json.include?("{{")
      e.probes.each { |p| assert_equal p["expected"], MekaV2::Grading.grade(e.payload, p["fields"])[:status] }
    end
    snapshot = Exercise.order(:id).pluck(:revision, :updated_at)
    import("MATH", MATH_UNIT)
    assert_equal snapshot, Exercise.order(:id).pluck(:revision, :updated_at)
    refute LexicalEntry.exists?(singular: "Afi")
    @user.update!(role: "reviewer")
    patch admin_record_path("exercises", ct), params: { stamp: ct.updated_at.iso8601(6), edit: '{"reference_seed":2}' }
    assert_redirected_to admin_root_path
    assert_equal before, ct.reload.revision
  end
end
