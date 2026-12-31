require "test_helper"
require_relative "../support/meka_v2_review_scope"
require "open3"
require "zip"

class MekaV2RenderingTest < ActionDispatch::IntegrationTest
  include MekaV2ReviewScope
  setup do
    user = User.create!(name: "Admin", email: "render@example.test", password: "local-test-password")
    post login_path, params: { email: user.email, password: "local-test-password" }
    assert_redirected_to admin_root_path
  end

  test "private answers start closed and all catalogue views use the manuscript order" do
    import_review_catalogue
    first = { "M-CI-N04" => "M-CI-N04-TRAIN", "M-CI-M01" => "M-CI-M01-COMPARERIBBONS1",
      "M-CI-C05" => "M-CI-C05-GAIN1", "CT-CI-A01" => "CI-CT-REQUEST", "R-CI-L01" => "R-CI-L01-E01",
      "M-CI-N06" => "M-CI-N06-SACHETS", "M-CI-P05" => "M-CI-P05-LOOSE1" }
    CurriculumUnit.includes(:exercises).each do |unit|
      expected = unit.exercises.sort_by { |ex| [ex.payload.dig("source", "origin", "page").to_i, ex.id] }.map(&:code)
      assert_equal expected, unit.exercises.order(MekaV2::Classroom::EXERCISE_ORDER).pluck(:code), unit.code
      next unless first.key?(unit.code)
      assert_equal first.fetch(unit.code), expected.first
      get admin_record_path("units", unit)
      assert_equal expected, texts("#exercices .unit-task > .row-link")
      get admin_catalogue_path(kind: "exercises", q: unit.code)
      assert_equal expected, texts(".data-table tbody td:first-child a")
      get admin_class_path("CI", subject: unit.subject, tab: "exercises", q: unit.code)
      assert_equal expected, css_select(".hub-table tbody tr").pluck("data-code")
      from_class = css_select(".hub-table .row-link").first["href"]
      show_exercise(expected.first)
      assert_select "details.private-answer.ci-answer:not([open]) > summary", /Corrigé privé · Relecture adulte/
      assert_select ".record-navigation a[rel=prev]", count: 0
      assert_select ".record-navigation a[rel=next] small", expected.second
      get from_class
      assert_select ".record-navigation a[rel=next] small", expected.second
      get css_select(".record-navigation a[rel=next]").sole["href"]
      assert_select ".record-navigation a[rel=prev] small", expected.first
    end
  end unless SCOPED

  test "reading maps numbered cases to the answer line and preserves typography" do
    %w[D01 D08 D12 F01 T04 P02].each { |ref| import_unit("READ", "R-CI-#{ref}") }
    { "D01-E02" => %w[h u n m], "D08-E04" => %w[Maman ouvre l’ armoire.],
      "D12-E05" => %w[boubou BOULON boulon BOUBOU], "F01-E01" => %w[Awa danse. Moussa tape des mains.],
      "T04-E03" => %w[Papa lave trois bols.] }.each do |ref, words|
      show_exercise("R-CI-#{ref}")
      assert_equal words, texts(".reading-case .case-value")
      assert_equal texts(".choice-list li"), texts(".reading-case small").map { |n| "Case #{n}" }
    end
    assert_select ".reading-case .weight-bold", "trois"
    show_exercise("R-CI-P02-E02")
    assert_select ".reading-case", count: 0
    show_exercise("R-CI-D01-E01")
    assert_select ".reading-support", "b"
    assert_select ".reading-case", count: 0
  end

  test "oral illustrations have accessible descriptions and each spoken slot belongs only to its card" do
    %w[C02 C03 T05].each { |ref| import_unit("READ", "R-CI-#{ref}") }
    %w[R-CI-C02-E01 R-CI-C03-E01 R-CI-T05-E01].each do |code|
      ex = show_exercise(code)
      assert_no_match(/sound_|Décor ·|cadre rectangulaire|médaillon rond/, css_select(".resolved-task").sole.text)
      assert_select ".reading-tile[role=img][aria-label]", count: ex.vision_sheet.fetch("scenes").values.sum(&:size)
      if code == "R-CI-C02-E01"
        assert_select ".reading-choices li > span, .reading-choices li small", count: 0
        assert_select ".reading-tile[aria-label='la tomate']"
      else
        assert_equal [code == "R-CI-T05-E01" ? "But" : "Histoire"], stimulus_texts("strong")
        assert_select ".spoken-choice", count: 4
        ex.vision_sheet.dig("scenes", "pick").each do |tile|
          slot = tile.fetch("slot")
          cue = ex.speech_specs.find { |spec| spec["field_id"] == slot }
          assert_select ".spoken-choice[data-slot='#{slot}']", text: cue.dig("stimulus_spec", "studio_text"), count: 1
        end
      end
    end
  end

  test "native sheets and boards show the supplied pieces, alternatives and direction of travel" do
    MekaV2::Importer.new(subject: "MATH").run!
    drawing = rendered_board("M-CI-C01-PLUS1")
    assert_equal %w[4 2 5 6], drawing.css(".story-row svg.items[data-item=mango], .choices-grid svg.items[data-item=mango]").map { |s| s["data-count"] }
    assert_equal [4, 2, 5, 6], drawing.css(".story-row svg.items, .choices-grid svg.items").map { |s| s.css("g").size }
    assert_equal "4", drawing.at_css(".work-area .tray-items svg")["data-count"]
    assert_equal ["Panier A", "Panier B"], drawing.css(".choice-title").map(&:text)
    assert_equal ["Au début dans le panier", "Son frère ajoute"], drawing.css(".cap").first(2).map(&:text)
    assert_equal 2, drawing.css("button[data-piece]").size
    assert_select ".collection-choices button[data-choice]", count: 2
    refute_match(/[→↑↓]|En haut|En bas/, drawing.text)

    drawing = rendered_board("M-CI-N01-PLUS")
    assert_equal 9, drawing.css(".mp-object").size
    assert_equal 11, drawing.css("[data-match]").size
    refute_match(/En haut|En bas|Nulle part/, drawing.text)

    drawing = rendered_board("M-CI-N04-TRAIN")
    assert_includes drawing.css(".sheet text").map(&:text), "Départ à gauche →"
    assert_equal 5, drawing.css(".ci-object").size
    assert_equal 1, drawing.css(".ci-object.marked .star").size
    assert_includes rendered_board("M-CI-N04-RANG").css(".sheet text").map(&:text), "← Départ à droite"

    # The pupil makes a pack in the first exercise. The next task starts
    # with an already tied pack, as specified by support_layout.
    assert_equal 16, rendered_board("M-CI-N06-PANIERS").css(".singles [data-token]").size
    drawing = rendered_board("M-CI-N07-ETUI")
    assert_equal 10, drawing.css(".decade.packed [data-token]").size
    assert_equal 3, drawing.css(".singles [data-token]").size
  end unless SCOPED

  test "the geometry and measurement figures precede folded coordinates and appear once per exercise" do
    %w[M-CI-G05 M-CI-G06 M-CI-M02].each { |code| import_unit("MATH", code) }
    drawing = rendered_board("M-CI-G05-SOLIDORFLAT1")
    assert_equal 1, drawing.css(".sp-object svg circle").size
    %w[front profile].each { |view| assert_equal 1, drawing.css("[data-view='#{view}'] svg circle").size }
    assert_select ".technical-section details.support-coordinates summary", "Coordonnées du support"
    assert_select ".support-coordinates[open]", count: 0
    assert_select ".support-coordinates tbody td", count: 7

    drawing = rendered_board("M-CI-G06-CELLTRIP1")
    assert_equal 1, drawing.css(".board .sp-origin").size
    assert_equal %w[droite bas], drawing.css(".board [data-arrow]").map { |g| g["data-arrow"] }
    assert_equal %w[soleil fleur chat poisson], drawing.css(".board .sp-stop").map { |g| g["data-name"] }
    assert_equal 4, drawing.css("button[data-do='sp-step']").size

    drawing = rendered_board("M-CI-M02-WEIGHPARCELS1")
    assert_equal 1, drawing.css(".m-scales [data-parcel='rouge'][data-size='gros']").size
    assert_equal 1, drawing.css(".m-scales [data-parcel='bleu'][data-size='petit']").size
    assert_equal 2, drawing.css(".m-guess .m-predict").size
    exercise = Exercise.find_by!(code: "M-CI-M02-WEIGHPARCELS1")
    payload = exercise.payload.deep_dup
    payload["steps"] << payload["steps"].first.merge("prompt" => "Et ensuite ?")
    exercise.update!(payload: payload, revision: Meka::Exercise.digest(payload))
    show_exercise(exercise.code)
    assert_select ".resolved-task .prompt", "Et ensuite ?"
    assert_select ".resolved-task .support-table", count: 0
    assert_select ".resolved-task .material-preview", count: 1
  end unless SCOPED

  test "the six calculation units render stories, responses and public lesson drawings" do
    import_calculation
    CODES.each do |code|
      unit = CurriculumUnit.find_by!(code: code)
      get admin_record_path("units", unit)
      assert_response :success
      assert_select ".unit-task .material-preview", count: 6
      assert_select ".lesson-content .material-preview", count: 8
      turned = css_select(".source-body .pdf-frame:has(.quarter-turn)").map { |a| a["data-description"] }
      expected = %w[M-CI-C04 M-CI-C05].include?(code) ? ["Guide des mathématiques au CI · page physique 16"] : []
      assert_equal expected, turned
      tabs = css_select(".source-panel > .src-tabs > button")
      sections = css_select(".source-body section").index_by { |section| section["id"] }
      sources = tabs.map { |tab| sections.fetch(tab["aria-controls"]) }
      assert_equal [5, 3, 7, 4, 2, 5].fetch(CODES.index(code)), sources.size
      sources.each do |source|
        refute_match(/Non renseigné/, source.at_css(".src-note").text)
        assert_includes source.at_css(".src-note small").text, "relecture MEKA V2-1 · à valider"
      end
      cards = css_select(".lesson-content .material-preview script").map { |node| JSON.parse(node.text) }
      assert_equal %w[visual levels levels levels levels levels examples examples], cards.pluck("role")
      render_materials(cards).each do |out|
        assert_match(/calc-stage/, out.fetch("board"))
        refute_match(/undefined|NaN|Infinity|<button/, out.fetch("board"))
      end
      unit.exercises.each do |exercise|
        show_exercise(exercise.code)
        assert_select ".collection-task .scene", exercise.payload.dig("steps", 0, "scene")
        assert_select ".collection-task .prompt", exercise.payload.dig("steps", 0, "prompt")
        assert_select ".collection-task .material-preview", count: 1
        assert_select ".collection-task .support-coordinates", count: 0
        if exercise.payload.dig("source", "support", "type") == "tableau"
          assert_select ".technical-section:not([open]) .support-coordinates", count: 1
        end
        fields = exercise.payload.dig("interaction", "fields")
        assert_equal fields.flat_map { |f| f.fetch("options") }, texts(".collection-answers [data-choice]")
        assert_equal fields.select { |f| f["type"] == "choix" }.pluck("label"),
          css_select(".collection-choices").pluck("aria-label")
        numeric = fields.select { |f| f.fetch("type") == "entier" }
        assert_equal numeric.pluck("id"), css_select(".collection-number input[inputmode=numeric]").pluck("data-response-field")
        assert_equal numeric.pluck("label"), texts(".collection-number span")
        assert_select "#edition .collection-inputs", /actor/
        assert_select ".source-body section:not([hidden]) .pdf-frame + .src-error + .src-meta + .src-note"
      end
    end
  end unless MATCHING

  test "illustrated calculation keeps quantities and gestures in the order of the public story" do
    import_calculation
    drawing = rendered_board("M-CI-C02-VOIR1")
    assert_equal %w[5 3 4], drawing.css(".calc-items[data-item=mango]").pluck("data-count")
    assert_empty drawing.css(".calc-departure .calc-piece.is-crossed")
    assert_equal 5, drawing.css(".calc-departure button[data-calc-action=strike][aria-pressed=false]").size
    assert_equal ["Panier A", "Panier B"], drawing.css(".choice-title").map(&:text)
    assert_equal 2, drawing.css("[data-collection-choice]").size
    assert_select ".collection-choices button[data-choice]", count: 2
    refute_match(/jetons|En haut|En bas/i, drawing.text)
    empty = rendered_board("M-CI-C02-VIDE1")
    assert_equal ["3"], empty.css(".calc-items").pluck("data-count")
    refute_match(/Après|Vide · 0 orange/, empty.text)
    assert_equal %w[Oui Non], texts(".collection-choices button")
    eq = rendered_board("M-CI-C03-COTES1")
    assert_equal %w[2 4 3 3], eq.css(".calc-plate .calc-items").pluck("data-count")
    assert_equal 2, rendered_board("M-CI-C04-AVANT1").css(".calc-story .calc-piece").size
    assert_equal 2, rendered_board("M-CI-C05-DIX1").css(".calc-frame .calc-cell.free").size
    assert_includes texts(".collection-number span"), "Combien pour aller à 10 ?"
    removal = rendered_board("M-CI-C05-DIX2")
    assert_empty removal.css(".is-crossed")
    assert_equal 3, removal.css(".calc-vessel .calc-piece").size
    double = rendered_board("M-CI-C06-DOUBLE1")
    assert_equal %w[2 2], double.css(".calc-items[data-item=mango]").pluck("data-count")
    order = rendered_board("M-CI-C07-ORDRE1")
    assert_equal %w[2 5], order.css(".calc-items").pluck("data-count")
    assert_equal ["Panier de gauche", "Panier de droite", "En tout"], texts(".collection-number span")
  end unless MATCHING

  test "the 24 V2-2 tasks share the complete public instructions, options, drawings and source pages with the reader" do
    import_matching
    documents = {}
    page_count = 0
    MATCHING_CODES.each do |code|
      unit = CurriculumUnit.find_by!(code: code)
      get admin_record_path("units", unit)
      assert_response :success
      assert_select ".unit-task .material-preview", count: 6
      cards = css_select(".lesson-content .material-preview script").map { |node| JSON.parse(node.text) }
      assert_equal %w[visual levels levels levels levels levels examples examples], cards.pluck("role")
      render_materials(cards).each do |out|
        assert_match(/mp-stage/, out.fetch("board"))
        refute_match(/undefined|NaN|Infinity|<button|data-match=/, out.fetch("board"))
      end
      tabs = css_select(".src-tab").pluck("aria-controls")
      sections = css_select(".source-body section").index_by { |el| el["id"] }
      primary = css_select(".source-panel > .src-tabs > .src-tab")
      assert_equal [4, 6, 4, 3].fetch(MATCHING_CODES.index(code)), primary.size
      assert_equal [3, 3, 1, 0].fetch(MATCHING_CODES.index(code)), tabs.size - primary.size
      page_count += tabs.size
      pages = tabs.map do |id|
        section = sections.fetch(id)
        note = section.at_css(".pdf-frame + .src-error + .src-meta + .src-note")
        refute_match(/Non renseigné/, note.text)
        assert_includes note.text, "relecture MEKA V2-2 · à valider"
        section.at_css(".pdf-frame")["data-description"]
      end
      documents.merge!(pages.index_with(true))
      turned = css_select(".pdf-frame:has(.quarter-turn)").pluck("data-description")
      expected_turn = { "M-CI-N01" => 14, "M-CI-N05" => 15 }[code]
      assert_equal Array(expected_turn).map { |n| "Guide des mathématiques au CI · page physique #{n}" }, turned

      batch = MekaV2::Sources.json(MekaV2::Sources.catalogue("MATH").join("units", code, "v2_batch.json"))
      batch.fetch("exercises").each do |source|
        exercise = show_exercise(source.fetch("id"))
        body = source.fetch("public")
        assert_select ".resolved-task h2", "Ce que voit l’élève"
        assert_select ".collection-task .scene", body.fetch("situation")
        assert_select ".collection-task .prompt", body.fetch("instruction")
        assert_select ".collection-task .material-preview", count: 1
        assert_select ".collection-task .support-coordinates, .collection-task .private-answer, #edition[open]", count: 0
        assert_select ".source-panel .legal-banner[data-policy=INTERNAL_REVIEW_ONLY]", /source_reuse: BLOCKED/
        assert_equal pages.sort, css_select(".source-body .pdf-frame").pluck("data-description").sort
        assert_select ".source-body .pdf-frame + .src-error + .src-meta + .src-note", count: pages.size
        refute_includes response.body, "Énoncé résolu"
        fields = body.fetch("fields")
        assert_equal fields.flat_map { |f| Array(f["options"]) }.map(&:to_s), texts(".collection-answers [data-choice]")
        assert_equal fields.select { |f| f["type"] == "entier" }.pluck("id"), css_select(".collection-number input").pluck("data-response-field")
        assert_select "#edition .collection-inputs", /actor/
        pairs = exercise.template_defaults["editor_pairs"]
        assert_equal exercise.template_payload.fetch("constraints").any?, pairs.present?
        if pairs
          assert_equal pairs.fetch("rows").map { |a,bs| [a.to_s, bs.join(", ")] },
            css_select(".matching-pairs tbody tr").map { |row| row.css("th, td").map(&:text) }
        end
        data = JSON.parse(css_select(".collection-task .material-preview script").sole.text)
        refute_match(/"(correction|probes|private|editor_pairs|reference_inputs|expected|speech_specs)":/, data.to_json)
        assert_equal body.values_at("situation", "instruction"), data.fetch("view").values_at("scene", "prompt")
        next unless code == "M-CI-P01"

        assert_select ".collection-task .scene strong.story-question", /Combien .+\?/
        prompt = case source.fetch("id")
        when /SEEK/ then "Sans calculer, que cherche-t-on dans cette histoire ?"
        when /FIND/ then "Sans calculer, quel nombre connaît-on déjà ?"
        when /PICK/ then "Sans calculer, quels nombres servent à répondre ?"
        end
        assert_equal prompt, body.fetch("instruction")
      end
    end
    assert_equal [24, 21], [page_count, documents.size]
  end unless CALCULATION

  test "figures show the drawing action and both T02 field questions in field order" do
    import_unit("READ", "R-CI-T02")
    show_exercise("R-CI-T02-E04")
    assert_select ".resolved-task [data-stimulus=instruction] span", "Je veux tracer un dessin. Quel bouton choisir ?"
    show_exercise("R-CI-T02-E06")
    assert_equal ["Consigne", "Le mot en haut", "Le bouton en bas"], texts(".resolved-task .spoken-content strong")
    assert_equal ["Trouve le mot en haut. Écoute quelle action faire en bas.",
                  "Sur la première ligne, montre le mot écrit.",
                  "Je veux entendre la consigne. Quel bouton choisir ?"], texts(".resolved-task .spoken-content li span")
  end

  test "story, audio choices, illustrated cases and lesson labels can be reviewed without JSON" do
    %w[R-CI-C01 R-CI-L01].each { |code| import_unit("READ", code) }
    story = show_exercise("R-CI-C01-E01")
    assert_equal ["Histoire", "Question"], stimulus_texts("strong")
    assert_equal ["Ce soir, Aminata boit. Kadi dort.", "Qui dort ?"], stimulus_texts("span")
    assert_equal %w[Issa. Kadi. Yao. Aminata.], texts(".reading-choices .spoken-choice")
    assert_no_match(/sound_/, css_select(".resolved-task").sole.text)
    assert_equal story.speech_specs.filter_map { |s| s["stimulus_id"] }, texts(".exercise-speech details:not([open]) span small")
    assert_select ".speech-locks", /Audio non enregistré\s*Texte masqué à l’élève \(relecture adulte\)/
    assert_no_match(/media_available|transcript_visible/, css_select(".spoken-content").sole.text)
    assert_select ".reading-choices[data-atlas='READ-CI-7-RENDERING'] .reading-tile[data-kind='audio']", count: 4
    assert_equal 4, rendered_reading.size
    assert_select ".spoken-choice[data-slot='audio_4']", "Kadi."
    assert_select ".resolved-task audio", count: 0

    show_exercise("R-CI-C01-E05")
    assert_select ".field-kind", "Choix multiples · 2 réponses attendues"
    assert_equal ["le ballon", "le sac", "le bol", "la tomate"], css_select(".reading-choices .reading-tile").pluck("aria-label")

    vocab = show_exercise("R-CI-L01-E01")
    assert_select ".spoken-content li[data-stimulus='audio_1'] span", "La mangue."
    assert_select ".reading-choices[data-atlas='READ-CI-6-RENDERING'] .reading-tile[data-kind='object']", count: 4
    assert_equal 4, rendered_reading.uniq.size
    assert_equal ["Case 1", "Case 2", "Case 3", "Case 4"], texts(".reading-choices strong")
    assert_equal ["le bol", "la mangue", "la tomate", "le sac"], css_select(".reading-choices .reading-tile").pluck("aria-label")
    assert_equal %w[bol mangue tomate sac].map { |id| admin_satin_asset_image_path("#{id}-decor-preau") },
      css_select(".reading-choices .reading-satin").pluck("src")
    assert_select ".reading-choices li small, .reading-choices li > span", count: 0
    get admin_record_path("units", vocab.curriculum_unit)
    assert_response :success
    assert_select ".unit-preview[open]", count: 6
    assert_select ".unit-preview .spoken-content", count: 6
    assert_select ".unit-preview .spoken-content li span", "La mangue."
    assert_select ".unit-preview .reading-choices .reading-tile[data-kind='object']", minimum: 4
    assert_select ".unit-preview .reading-choices .reading-satin", minimum: 4
    assert_select ".unit-preview .private-answer", count: 0
    get admin_record_path("lessons", vocab.lesson)
    assert_response :success
    assert_equal ["Observation des dessins", "Mime", "Une image à la fois"], texts(".representations dt")
  end

  test "phonetics, rhymes and isolated sounds show their separate cues" do
    %w[R-CI-P01 R-CI-P03 R-CI-D04].each { |code| import_unit("READ", code) }
    show_exercise("R-CI-P01-E01")
    assert_equal ["Son 1", "Son 2"], stimulus_texts("strong")
    assert_select "[data-stimulus='audio_1'] .phonetics", %r{/ba/}
    assert_select "[data-stimulus='audio_2'] .phonetics", %r{/pa/}
    show_exercise("R-CI-P03-E01")
    assert_equal ["Modèle", "Carte 1", "Carte 2", "Carte 3", "Carte 4"], stimulus_texts("strong")
    assert_select "[data-stimulus='audio_1'] .phonetics", %r{/sak/}
    show_exercise("R-CI-D04-E01")
    assert_select ".spoken-content .phonetics", %r{/a/}
    assert_select ".spoken-content .articulation", /Voyelle ouverte/
    assert_no_match(/sound_/, css_select(".resolved-task").sole.text)
  end

  test "critical thinking preserves the positions, table and collapsed scripts" do
    import_unit("CT", "CT-CI-C01")
    drawing = rendered_board("CI-CT-DISCS")
    ex = Exercise.find_by!(code: "CI-CT-DISCS")
    assert_equal 4, ex.payload.dig("source", "support", "rows").size
    assert drawing.at_css(".cw svg")
    assert_equal ex.payload.dig("interaction","fields").size, drawing.css(".ci-field").size
    assert_select ".resolved-task table", count: 0
    assert_select ".technical-section .support-table", count: 1
    assert_select ".exercise-speech details[open]", count: 0
  end

  test "illustrated CT tables are folded outside the pupil view and horizontal necklaces are illustrated" do
    import_unit("CT", "CT-CI-A01")
    import_unit("CT", "CT-CI-L01")
    assert rendered_board("CI-CT-SEARCH").at_css("svg")
    illustrated = Exercise.find_by!(code: "CI-CT-SEARCH")
    support = illustrated.payload.dig("source", "support")
    assert_select ".resolved-task .support-table", count: 0
    assert_select ".technical-section:not([open]) .support-coordinates:not([open]) summary", "Tableau descriptif de la planche"
    assert_equal support.fetch("columns"), texts(".technical-section .support-table th")
    assert_equal support.fetch("rows").flatten, texts(".technical-section .support-table td")
    get admin_record_path("units", illustrated.curriculum_unit)
    assert_response :success
    assert_select "#exercices .material-preview[data-subject=CT]", count: 6
    assert_select "#exercices .support-table", count: 0

    assert rendered_board("CI-CT-RHYTHM").at_css(".cw svg")
    assert_select ".resolved-task .support-table", count: 0
    assert_select ".technical-section .support-table", count: 1
  end

  test "editing the number of pieces or the paint regenerates the native drawings from the stored support" do
    if MATCHING
      import_unit("MATH", "M-CI-N05")
      math = Exercise.find_by!(code: "M-CI-N05-FILETS")
      assert_equal %w[3 5], rendered_board(math.code).css(".mp-basket").pluck("data-quantity")
      MekaV2::Editor.apply!(math, { "reference_inputs" => { "left" => 7, "item" => "banana" } })
      changed = rendered_board(math.code)
      assert_equal %w[7 5], changed.css(".mp-basket").pluck("data-quantity")
      assert_equal 12, changed.css(".mp-object").size
      assert_includes texts(".collection-task .scene").sole, "7 bananes"
    elsif CALCULATION
      import_unit("MATH", "M-CI-C02")
      math = Exercise.find_by!(code: "M-CI-C02-VOIR1")
      assert_equal 5, rendered_board(math.code).css(".calc-departure .calc-piece").size
      MekaV2::Editor.apply!(math, { "reference_inputs" => { "start" => 4, "item" => "orange" } })
      changed = rendered_board(math.code)
      assert_equal 4, changed.css(".calc-departure [data-item=orange] .calc-piece").size
      assert_equal 2, changed.css(".calc-departure .is-crossed").size
      assert_includes texts(".collection-task .scene").sole, "4 oranges"
    else
      import_unit("MATH", "M-CI-C01")
      math = Exercise.find_by!(code: "M-CI-C01-TAS1")
      before = rendered_board(math.code)
      assert_equal 2, before.css(".basket-box").first.css("svg.items g").size
      MekaV2::Editor.apply!(math, { "reference_inputs" => { "first" => 1 } })
      after = rendered_board(math.code)
      assert_equal 1, after.css(".basket-box").first.css("svg.items g").size
      assert_equal "1 orange", after.css(".num").first.text
      assert_equal 1, after.css(".basket-box").first.css("[data-piece]").size
    end

    import_unit("CT", "CT-CI-C01")
    thinking = Exercise.find_by!(code: "CI-CT-DISCS")
    original = rendered_board(thinking.code).at_css(".ci-art").to_html
    MekaV2::Editor.apply!(thinking, { "reference_inputs" => { "layout" => 1 } })
    refute_equal original, rendered_board(thinking.code).at_css(".ci-art").to_html
    assert_equal 1, thinking.reload.template_defaults.dig("reference_inputs", "layout")
  end

  test "editing reading variables regenerates the pictures and speech together and replay preserves the edit" do
    unit = "R-CI-C01"
    import_unit("READ", unit)
    ex = Exercise.find_by!(code: "#{unit}-E05")
    show_exercise(ex.code)
    original_drawings = rendered_reading
    original = ex.attributes
    patch admin_record_path("exercises", ex), params: {
      stamp: ex.updated_at.iso8601(6), edit: { reference_seed: ex.template_defaults.fetch("analogue_seed") }.to_json
    }
    assert_redirected_to admin_record_path("exercises", ex)
    ex.reload
    assert_equal original.fetch("version_number") + 1, ex.version_number
    refute_equal original.fetch("vision_sheet"), ex.vision_sheet
    refute_equal original.fetch("speech_specs"), ex.speech_specs
    assert_equal MekaV2::ReadingScenes.identifier(ex.payload), ex.vision_sheet.fetch("scene_set")
    assert_equal "scene_#{Meka::Exercise.digest(ex.vision_sheet.fetch('scenes')).first(24)}", ex.vision_sheet.fetch("scene_set")
    assert ex.speech_specs.all? { |spec| spec.values_at("media_available", "transcript_visible") == [false, false] }
    assert_not ex.vision_sheet.fetch("media_available")
    show_exercise(ex.code)
    refute_equal original_drawings, rendered_reading
    assert_equal ex.vision_sheet.dig("scenes", "pick").pluck("element"), css_select(".reading-choices .reading-tile").pluck("aria-label")
    assert_equal ex.speech_specs.filter_map { |s| s.dig("stimulus_spec", "studio_text") }, stimulus_texts("span")

    saved = ex.attributes
    # Simulate receipts predating the addition of scenes for edited and untouched rows.
    unedited = Exercise.find_by!(code: "#{unit}-E01")
    sheet = unedited.vision_sheet
    Exercise.where(id: [ex.id, unedited.id]).update_all(vision_sheet: nil)
    import_unit("READ", unit)
    assert_equal saved.except("updated_at"), ex.reload.attributes.except("updated_at")
    assert_equal sheet, unedited.reload.vision_sheet
    snapshot = [ex, unedited].map(&:attributes)
    import_unit("READ", unit)
    assert_equal snapshot, [ex, unedited].map { |record| record.reload.attributes }
  end

  test "an unchanged audio layout follows the new story and rejects inconsistent slots" do
    import_unit("READ", "R-CI-C01")
    ex = Exercise.find_by!(code: "R-CI-C01-E01")
    sheet, speech = ex.vision_sheet, ex.speech_specs
    MekaV2::Editor.apply!(ex, { "reference_seed" => ex.template_defaults.fetch("analogue_seed") })
    assert_equal sheet, ex.reload.vision_sheet
    refute_equal speech, ex.speech_specs
    show_exercise(ex.code)
    stimuli = ex.speech_specs.select { |s| s["stimulus_id"] }.index_by { |s| s["field_id"] }
    sheet.dig("scenes", "pick").each do |tile|
      slot = tile.fetch("slot")
      text = stimuli.fetch(slot).dig("stimulus_spec", "studio_text")
      assert_select ".spoken-choice[data-slot='#{slot}']", text
      assert_select ".spoken-content [data-stimulus='#{slot}']", count: 0
    end
    codes = ex.template_defaults.fetch("variable_bank_codes")
    assert_raises(ArgumentError) { MekaV2::ReadingScenes.build(ex.payload, sheet.fetch("scenes"), codes, []) }
    invalid = sheet.fetch("scenes").deep_dup
    invalid.fetch("pick").reverse!
    assert_raises(ArgumentError) { MekaV2::ReadingScenes.build(ex.payload, invalid, codes, ex.speech_specs) }
  end

  test "the multiple choice count respects the field before looking at other steps" do
    field = { "type" => "selection_multiple", "id" => "places" }
    helper = ApplicationController.helpers
    steps = { "cards" => 3, "places" => 2 }.map do |key, count|
      { "data" => { "parameters" => [
        { "id" => "expected_count", "value" => count }, { "id" => "expected_count_field", "value" => key }
      ] } }
    end
    assert_equal "Choix multiples · 2 réponses attendues", helper.field_description({ "steps" => steps }, field)
    assert_equal "Choix multiples · 4 réponses attendues", helper.field_description({}, field.merge("expected_count" => 4))
  end

  test "the complete catalogue resolves expected counts, representations, native boards and reading illustrations" do
    import_review_catalogue
    helper = ApplicationController.helpers
    counts = Hash.new(0)
    codes = %w[READ-CI-6-RENDERING READ-CI-7-RENDERING]
    atlases = VariableBank.where(kind: "visual_atlas", subject: "READ", code: codes)
      .pluck(:code, :entries).to_h.transform_values { |data| data.slice("drawing", "atlas") }
    assert_equal codes, atlases.keys.sort
    boards, scenes, ct_illustrations = {}, [], {}
    Exercise.preload(:lesson).find_each(batch_size: 50) do |ex|
      ex.payload.dig("interaction", "fields").each do |field|
        next unless field["type"] == "selection_multiple"
        count = ex.payload.dig("correction", "controls").find { |c| c["field"] == field["id"] }.fetch("reference").size
        assert_equal "Choix multiples · #{count} réponses attendues", helper.field_description(ex.payload, field), ex.code
        counts[:multiple] += 1
      end
      if ex.template_engine == "read_material"
        stimuli = helper.reading_stimuli(ex)
        counts[:spoken] += 1 if stimuli.any?
        counts[:stimuli] += stimuli.size
        next unless (sheet = ex.vision_sheet)
        counts[:scenes] += 1
        ex.payload.dig("interaction", "fields").each { |field| scenes << MekaV2::VisualMaterial.reading(sheet, field) }
      else
        boards[ex.code] = MekaV2::VisualMaterial.board(ex)
        ct_illustrations[ex.code] = MekaV2::VisualMaterial.illustrated_ct?(ex) if ex.template_engine == "ct_context"
        counts[[ex.template_engine, ex.payload.dig("source", "support", "type")]] += 1
      end
    end

    render_materials(scenes, atlases).each do |result|
      result.fetch("tiles").each do |svg|
        root = Nokogiri::XML(svg, &:strict).root
        assert_equal "0 0 240 200", root["viewBox"]
        assert_empty root.css("script, image, foreignObject")
        counts[:tiles] += 1
        counts[:parts] += root.element_children.size
      end
    end
    assert_equal [55, 126, 513, 54, 248, 3702], counts.values_at(:multiple, :spoken, :stimuli, :scenes, :tiles, :parts)
    support_counts, grids, sheets, collections, lessons = if MATCHING
      [[12, 12, 0, 60], 6, 0, 24, 95]
    elsif CALCULATION
      [[14, 22, 0, 60], 7, 0, 36, 97]
    else
      [[62, 140, 2, 60], 31, 136, 66, 86]
    end
    assert_equal support_counts, counts.values_at(["math_declarative", "grille"], ["math_declarative", "tableau"],
      ["math_declarative", nil], ["ct_context", "tableau"])
    assert_equal grids, boards.values.select { |d| d.dig("view", "support", "type") == "grille" }.pluck("family").uniq.size

    originals = catalogue_views
    assert_equal originals.keys.sort, boards.keys.sort
    output = render_materials(boards.values)
    reference = render_materials(boards.keys.map { |code| originals.fetch(code) })
    boards.keys.each_with_index do |code, i|
      assert_equal reference[i], output[i], code
      assert output[i].fetch("board").present?, code
      assert_equal output[i].fetch("board").include?("<svg"), ct_illustrations[code], code if ct_illustrations.key?(code)
      refute_match(/undefined|NaN|Infinity|(?i:<(?:script|foreignObject|image)\b)/, output[i].values.join, code)
    end
    assert_equal sheets, output.count { |data| data["sheet"] }
    assert_equal collections, output.count { |data| data.fetch("board").include?("collection-stage") }
    assert_equal 60, boards.values.zip(output).count { |data, html| data["subject"] == "CT" && html["board"].include?("<svg") }
    assert_equal lessons, Lesson.count
    Lesson.find_each do |lesson|
      Array(lesson.representations["alternatives"]).each do |rep|
        assert Admin::ExercisesHelper::REPRESENTATIONS.key?(rep.fetch("id")), lesson.code
      end
    end
  end

  test "upper grade spoken sources are transcribed for adult review while pupil media stays locked" do
    %w[R-CP2-C01 R-CE1-C09 R-CE2-C07].each do |code|
      MekaV2::Importer.new(subject: "READ", grade: code.split("-")[1], lot: code).run!
      exercise = show_exercise("#{code}-E01")
      story = exercise.speech_specs.find { |s| s["field_id"] == "story" }
      assert_equal "spoken_source", story.fetch("kind")
      assert_equal [false, false], story.values_at("transcript_visible", "media_available")
      text = story.fetch("transcript").squish
      assert_not_empty text
      assert_includes css_select(".exercise-speech").text.squish, text
      assert_select ".exercise-speech", { text: /Référence sonore seule/, count: 0 }
      assert_select ".resolved-task audio", 0
      next unless code == "R-CP2-C01"

      assert_includes css_select(".spoken-content [data-stimulus=story]").text.squish, text
      assert_select ".speech-locks", /Texte masqué à l’élève/
    end
  end

  private

  # The HTML catalogues are independent reference fixtures. No test imports
  # the private cases, scripts or answers into the browser modules.
  def catalogue_views
    sources = MekaV2::Sources
    archive = Rails.root.join("vendor/meka_v2/maths_ci_v2_4.sha256")
    hash = sources.inventory(archive, sources::LEGACY_CI_PINS.fetch("MATH")).fetch("index.html")
    math = sources.checked_bytes(sources.catalogue("MATH"), "index.html", hash).force_encoding("UTF-8")
    units = JSON.parse(math.split('id="catalogue">', 2).last.split("</script>", 2).first).fetch("units")
    # Compare revised CI boards against the republished, signed reader.
    # All other references stay pinned to the original CI edition.
    revised = MekaV2::CatalogueEditions.index.keys.grep(/\AM-CI-/)
    if revised.any?
      current = sources.read(sources.catalogue("MATH").join("index.html")).force_encoding("UTF-8")
      entries = JSON.parse(current.split('id="catalogue">', 2).last.split("</script>", 2).first).fetch("units")
      by_code = entries.index_by { |row| row.dig("unit", "id") }
      assert_equal revised.sort, (revised & units.map { |row| row.dig("unit", "id") }).sort
      units = units.map do |unit|
        code = unit.dig("unit", "id")
        revised.include?(code) ? by_code.fetch(code) : unit
      end
    end
    views = {}
    units.each do |unit|
      next unless unit.dig("unit", "grade") == "CI"
      next if SCOPED && !CODES.include?(unit.dig("unit", "id"))
      autonomy = unit.fetch("autonomy").slice("messages", "support_layout", "tools", "task_tools")
      autonomy["interaction"] = unit.dig("autonomy", "interaction").slice("choice_icons", "keypad", "single_digit_fields") if autonomy.dig("support_layout", "illustrated_ci")
      unit.fetch("cases").each do |entry|
        view = entry.fetch("view")
        views[entry.fetch("id")] = { "subject" => "MATH", "unitCode" => unit.dig("unit", "id"), "exerciseCode" => entry.fetch("id"), "view" => view, "autonomy" => autonomy,
          "bbox" => view["support"] && [0.075, 0.12, 0.85, 0.29] }
      end
    end
    MekaV2::Sources.unit_folders("CT", grade: "CI").each do |folder|
      unit = { "batch" => sources.json(folder.join("v2_batch.json")) }
      supports = unit.dig("batch", "supports").index_by { |support| support.fetch("id") }
      unit.dig("batch", "exercises").each do |ex|
        views[ex.fetch("id")] = { "subject" => "CT", "support" => supports.fetch(ex.fetch("support")) }
      end
    end
    views
  end

  def render_materials(materials, atlases = {})
    input = JSON.generate(materials: materials, atlases: atlases)
    refute_match(/"(?:correction|private|speech_specs|studio_text|transcript|template_defaults|reference_inputs)":/, input)
    out, err, status = Open3.capture3("node", Rails.root.join("script/v2_render_materials.mjs").to_s, stdin_data: input)
    assert status.success?, err
    JSON.parse(out)
  end

  def rendered_board(code)
    exercise = show_exercise(code)
    assert_select ".material-preview[data-controller='exercise-material']", count: 1
    data = JSON.parse(css_select(".material-preview script[type='application/json']").sole.text)
    assert_equal MekaV2::VisualMaterial.board(exercise, task: MekaV2::VisualMaterial.pilot?(exercise)), data
    result = render_materials([data]).sole
    Nokogiri::HTML5.fragment(result.values.join)
  end

  def rendered_reading
    atlas = css_select("script[id^='meka-atlas-']").sole
    banks = { atlas["id"].delete_prefix("meka-atlas-") => JSON.parse(atlas.text) }
    inputs = css_select(".reading-choices script[type='application/json']").map { |el| JSON.parse(el.text) }
    render_materials(inputs, banks).flat_map { |result| result.fetch("tiles") }
  end

  def import_unit(subject, code)
    MekaV2::Importer.new(subject: subject, lot: code).run!
  end

  def show_exercise(code)
    record = Exercise.find_by!(code: code)
    get admin_record_path("exercises", record)
    assert_response :success
    assert_select ".resolved-task", count: 1
    record
  end

  def stimulus_texts(selector)
    css_select(".spoken-content li[data-stimulus^=audio_]")
      .flat_map { |item| item.css(selector).map { |node| node.text.strip } }
  end

  def texts(selector)
    css_select(selector).map { |node| node.text.strip }
  end
end
