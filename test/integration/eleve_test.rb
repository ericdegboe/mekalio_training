require "test_helper"

class EleveTest < ActionDispatch::IntegrationTest
  PASSWORD = "Un cahier de test 2026"

  test "a family registers separately, has grade specific defaults and unlocks the parent area" do
    post eleve_inscription_path, params: { consent: "1",
      account: { email: "nouvelle-famille@example.test", password: PASSWORD, password_confirmation: PASSWORD } }
    assert_redirected_to eleve_parent_path
    family = Pupil::Family.find_by!(email: "nouvelle-famille@example.test")
    MekaV2::Sources::GRADES.each do |grade|
      post eleve_profiles_path, params: { profile: { nickname: "Cahier #{grade}", grade: grade } }
      assert_redirected_to eleve_parent_path
    end
    assert_equal ["CI", "CP2"], family.profiles.where(auto_read: true).order(:grade).pluck(:grade)
    profile = family.profiles.find_by!(grade: "CM2")
    post eleve_select_profile_path(profile)
    assert_redirected_to eleve_root_path
    follow_redirect!
    assert_select "h1", "Mon primaire"
    assert_select "img", count: 3
    get eleve_parent_path
    assert_select "input[type=password]"
    post eleve_parent_access_path, params: { password: PASSWORD }
    assert_redirected_to eleve_parent_path
    follow_redirect!
    assert_select ".pupil-parent-profile summary", count: 7
    assert_select ".pupil-parent-profile[open]", count: 0
    patch eleve_profile_path(profile), params: { profile: { auto_read: "1" } }
    assert profile.reload.auto_read?
    get admin_root_path
    assert_redirected_to login_path
    get admin_source_page_path(sha256: "0" * 64, page: 1)
    assert_response :forbidden
  end

  test "reading units without any playable audio exercise are hidden from the child" do
    import("READ", "CI", "R-CI-T03")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "R-CI-T03")
    assert unit.exercises.all? { |exercise| MekaV2::Pupil::Task.new(exercise).audio_blocked? }

    get eleve_root_path(matiere: "READ", classe: "CI")
    assert_response :success
    assert_select "a[href=?]", eleve_unit_path(unit), count: 0
    get eleve_unit_path(unit)
    assert_response :not_found
    post start_eleve_unit_path(unit)
    assert_response :not_found
    assert_empty child.studies
  end

  test "binary questions ask for evidence before showing a demonstration and a fresh card" do
    import("MATH", "CI", "M-CI-C01")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CI-C01")
    post start_eleve_unit_path(unit)
    study = child.studies.find_by!(curriculum_unit: unit)
    original_id = study.exercise_id
    assert MekaV2::Pupil::StudyFlow.new(study).binary?
    wrong = answer_for(study.exercise, wrong: true)
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: wrong }
    assert_equal "proof", study.reload.phase
    follow_redirect!
    assert_select "legend", "Qu’est-ce qui t’aide à trouver la réponse ?"
    assert_select "fieldset [data-speak-text]", "Qu’est-ce qui t’aide à trouver la réponse ?"
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, repere: "support", answer: wrong }
    assert_equal "demonstration", study.reload.phase
    turn = study.turns.order(:turn_index).last
    assert_equal "proof", turn.phase
    assert_equal "support", turn.repere
    assert_equal "DEMONTRER", turn.mode_attendu
    assert_equal "FAUX", turn.verdict_deterministe
    follow_redirect!
    assert_select "h2", "Regardons ensemble"
    post advance_eleve_unit_path(unit), params: { turn: study.turn_token }
    assert_equal "exercise", study.reload.phase
    assert study.analogue?
    assert_not_equal original_id, study.exercise_id
    assert_equal 0, study.errors_count
    turn = study.turns.order(:turn_index).last
    assert_equal [3, original_id, "demonstration", "DEMONTRER", nil],
      [turn.turn_index, turn.exercise_id, turn.phase, turn.mode_attendu, turn.submitted_answer]
  end

  test "a numerical exercise reveals its authored demonstration on the fourth incorrect response" do
    import("MATH", "CP2", "M-CP2-M03")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CP2-M03")
    post start_eleve_unit_path(unit)
    study = child.studies.find_by!(curriculum_unit: unit)
    field = study.exercise.payload.dig("interaction", "fields", 0, "id")
    follow_redirect!
    assert_select 'input[inputmode="numeric"][name="answer[litres]"]'
    assert_select "#answer_litres_hint", count: 0
    assert_select ".pupil-response legend.pupil-visually-hidden", count: 1
    assert_select "[data-pupil-table][data-pupil-fallback] table"
    assert_select "[data-pupil-repeats-table]", count: 1
    flow = MekaV2::Pupil::StudyFlow.new(study)
    assert_equal 4, flow.threshold
    4.times do |attempt|
      post answer_eleve_unit_path(unit), params: { turn: study.reload.turn_token, answer: { field => "987" } }
      assert_equal attempt == 3 ? "demonstration" : "exercise", study.reload.phase
    end
    follow_redirect!
    assert_select "h2", "Regardons ensemble"
    assert_includes response.body, study.exercise.payload.dig("correction", "answer")
  end

  test "a decimal field shows the requested unit and accepts the French decimal separator" do
    import("MATH", "CM2", "M-CM2-P11")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CM2-P11")
    post start_eleve_unit_path(unit)
    study = child.studies.find_by!(curriculum_unit: unit)
    follow_redirect!
    assert_select 'input[inputmode="decimal"][name="answer[masse]"]'
    assert_select '#answer_masse_unit', text: "kg"
    assert_select '#answer_masse_hint', text: /virgule/

    value = study.exercise.payload.dig("correction", "controls", 0, "reference").tr(".", ",")
    assert_equal "4,5", value
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { masse: "#{value} KG" } }
    assert_equal "summary", study.reload.phase
  end

  test "the ordered passage has a slot for each label and preserves the chosen order" do
    import("MATH", "CE1", "M-CE1-N01")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CE1-N01")
    exercise = unit.exercises.find_by!(code: "M-CE1-N01-MOTS2")
    study = child.studies.create!(curriculum_unit: unit, exercise: exercise, seen_ids: [exercise.id])
    field = exercise.payload.dig("interaction", "fields").first
    indices = exercise.payload.dig("correction", "controls", 0, "reference").map { |value| field.fetch("options").index(value) }

    get practice_eleve_unit_path(unit)
    assert_select '#answer_mots_hint', text: "Du premier au dernier."
    assert_select 'form[data-grading-form][aria-label="Réponse"]', count: 1
    assert_select 'input[type="submit"][value="Vérifier"]', count: 1
    assert_select 'select[name="answer[mots][]"]', count: 3
    assert_select 'input[type="checkbox"][name="answer[mots][]"]', count: 0
    assert_equal 3, MekaV2::Pupil::StudyFlow.new(study).threshold
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { mots: indices.reverse } }
    assert_equal "exercise", study.reload.phase
    assert_equal 1, study.errors_count
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { mots: indices } }
    assert_equal "summary", study.reload.phase
  end

  test "multiple choices say how many to mark and reject a larger selection without penalty" do
    import("READ", "CI", "R-CI-D01")
    import("CT", "CP2", "CT-CP2-C01")
    child = login_child
    [["R-CI-D01", "R-CI-D01-E06", "lines", 3], ["CT-CP2-C01", "CP2-CT-YARD", "selected", 2]].each do |unit_code, code, id, count|
      unit = CurriculumUnit.find_by!(code: unit_code)
      exercise = unit.exercises.find_by!(code: code)
      study = child.studies.create!(curriculum_unit: unit, exercise: exercise, seen_ids: [exercise.id])
      field = exercise.payload.dig("interaction", "fields").find { |item| item.fetch("id") == id }

      get practice_eleve_unit_path(unit)
      assert_select 'form[data-grading-form][aria-label="Réponse"]', count: 1
      assert_select 'input[type="submit"][value="Vérifier"]', count: 1
      assert_select 'fieldset[data-answer-count=?]', count.to_s do
        if exercise.payload.dig("interaction", "fields").one?
          assert_select '#answer_' + id + '_hint', text: "Coche #{count} réponses."
        else
          assert_select ".pupil-answer-guide", count: 0
          assert_select "legend [data-speak-text]", text: field.fetch("label")
        end
        assert_select "[data-answer-progress]", count: 1
        assert_select 'input[type="checkbox"]', count: field.fetch("options").size
      end
      post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { id => (0..count).to_a } }
      assert_equal 0, study.reload.errors_count
      follow_redirect!
      assert_select '.pupil-notice', text: "Coche exactement #{count} réponses."

      control = exercise.payload.dig("correction", "controls").find { |item| item.fetch("field") == id }
      values = control.fetch("reference").reverse
      indices = field["indexing"] == "position_zero" ? values : values.map { |value| field.fetch("options").index(value) }
      post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: answer_for(exercise).merge(id => indices) }
      assert_equal "summary", study.reload.phase
    end
  end

  test "the timeline marks its table as a fallback only after the board loads" do
    import("MATH", "CI", "M-CI-M04")
    login_child
    unit = CurriculumUnit.find_by!(code: "M-CI-M04")
    post start_eleve_unit_path(unit)
    follow_redirect!

    assert_select "[data-pupil-native-board][data-pupil-repeats-table] [data-controller=exercise-material]"
    assert_select "[data-pupil-table] table thead th", count: 3
    assert_select 'form[data-grading-form] input[type="submit"][value="Vérifier"]', count: 1
  end

  test "technical equation cells are a fallback for the illustrated equality board" do
    import("MATH", "CI", "M-CI-C03")
    login_child
    unit = CurriculumUnit.find_by!(code: "M-CI-C03")
    post start_eleve_unit_path(unit)
    follow_redirect!

    assert_select "[data-pupil-native-board][data-pupil-repeats-table] [data-controller=exercise-material]"
    assert_select "[data-pupil-table] table caption", "Les oranges"
    assert_select 'form[data-grading-form] input[type="submit"][value="Vérifier"]', count: 1
  end

  test "a repeated satin illustration is stored once inside the pupil board" do
    import("MATH", "CP2", "M-CP2-C06")
    login_child
    unit = CurriculumUnit.find_by!(code: "M-CP2-C06")
    post start_eleve_unit_path(unit)
    follow_redirect!

    assert_select ".pupil-board img" do |images|
      svg = Nokogiri::XML(Base64.decode64(images.first["src"].split(",", 2).last))
      definitions = svg.xpath("//*[local-name()='symbol' and starts-with(@id, 'pupil-satin-')]")
      references = svg.xpath("//*[local-name()='use' and starts-with(@href, '#pupil-satin-')]")
      assert_operator definitions.size, :>, 0
      repeated = references.map { |node| node["href"].delete_prefix("#") }.tally
      id = repeated.find { |_, count| count > 1 }&.first
      assert id, "Le visuel répété doit réutiliser le même symbole"
      pictures = definitions.select { |node| node["id"] == id }
      assert_equal 1, pictures.size
      assert pictures.first.at_xpath("./*[local-name()='image']")["href"].start_with?("data:image/png;base64,")
    end
  end

  test "a probability bag preserves each colour count and leaves keys and wheels alone" do
    import("MATH", "CM2", "M-CM2-G13")
    { "ISSUE1" => [2, 6], "ISSUE2" => [4, 9], "CHANCES1" => [2, 4], "PREVISION1" => [18],
      "CHANCES2" => [], "PREVISION2" => [] }.each do |suffix, counts|
      exercise = Exercise.find_by!(code: "M-CM2-G13-#{suffix}")
      board = MekaV2::Pupil::ReaderBoard.new(exercise, theme: "dark").call
      svg = Nokogiri::XML(Base64.decode64(board.fetch("drawings").first.split(",", 2).last))
      tokens = svg.xpath("//*[local-name()='use' and starts-with(@href, '#pupil-satin-')]")
      colours = tokens.group_by { |token| token["style"][/filter: ([^;]+)/, 1] }
      assert_equal counts, colours.values.map(&:size).sort, suffix
    end
  end

  test "the thinking lesson sends the satin versions with the original card positions" do
    import("CT", "CI", "CT-CI-O01")
    login_child
    get eleve_unit_path(CurriculumUnit.find_by!(code: "CT-CI-O01"))

    assert_select "script[data-exercise-material-target=input]" do |tags|
      material = JSON.parse(tags.first.text)
      cards = material.fetch("satin").values.sole.fetch("placements")
      assert_equal [[2, 4], [3, 4], [4, 4], [5, 4]], cards.pluck("path")
      assert_equal %w[chat-uni-fermes chat-raye-ouverts chat-raye-fermes chat-uni-ouverts],
        cards.pluck("url").map { |url| url.split("/").last }
    end
  end

  test "a fraction is entered in two labeled boxes and graded in its required form" do
    import("MATH", "CM2", "M-CM2-C05")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CM2-C05")
    post start_eleve_unit_path(unit)
    study = child.studies.find_by!(curriculum_unit: unit)
    follow_redirect!

    assert_select ".pupil-page-heading h1", unit.title
    assert_select '.pupil-page-heading a[aria-label="Revoir la leçon"][href=?] svg', eleve_unit_path(unit)
    assert_select 'label[for="produit_numerator"]', text: "Numérateur"
    assert_select 'label[for="produit_denominator"]', text: "Dénominateur"
    assert_select 'input[name="answer[produit][numerator]"][inputmode="numeric"]'
    assert_select 'input[name="answer[produit][denominator]"][inputmode="numeric"]'
    assert_select ".pupil-board img[data-pupil-repeats-table]" do |images|
      assert_includes images.first["alt"], "2/7"
    end
    assert_select "[data-pupil-table] table"
    refute_includes response.body, "Le cahier d’exercices"

    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { produit: { numerator: "8", denominator: "" } } }
    assert_equal 0, study.reload.errors_count
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { produit: { numerator: "16", denominator: "14" } } }
    assert_equal 1, study.reload.errors_count
    follow_redirect!
    assert_select ".pupil-guidance [data-speak-text]", /numérateur et le dénominateur par un même nombre/
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { produit: { numerator: "8", denominator: "7" } } }
    assert_equal "summary", study.reload.phase
  end

  test "a multiple choice exercise reaches its demonstration on the third incorrect response" do
    import("CT", "CI", "CT-CI-O01")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "CT-CI-O01")
    exercise = unit.exercises.find_by!(code: "CI-CT-LINEBLOCK")
    study = child.studies.create!(curriculum_unit: unit, exercise: exercise, seen_ids: [exercise.id])
    assert_equal 3, MekaV2::Pupil::StudyFlow.new(study).threshold
    3.times do |attempt|
      post answer_eleve_unit_path(unit), params: { turn: study.reload.turn_token, answer: answer_for(exercise, wrong: true) }
      assert_equal attempt == 2 ? "demonstration" : "exercise", study.reload.phase
    end
  end

  test "notions link to prerequisites while the suspended oral unit remains inaccessible" do
    import("READ", "CP2", "R-CP2-F04")
    import("READ", "CM1", "R-CM1-T08")
    login_child

    hold = CurriculumUnit.find_by!(code: "R-CP2-F04")
    get eleve_unit_path(hold)
    assert_response :not_found
    post start_eleve_unit_path(hold)
    assert_response :not_found
    get eleve_root_path(matiere: "READ", vue: "notion")
    assert_response :success
    refute_includes response.body, eleve_unit_path(hold)

    optional = CurriculumUnit.find_by!(code: "R-CM1-T08")
    get eleve_unit_path(optional)
    assert_select "a", text: /Je passe/
    get eleve_root_path(matiere: "READ", classe: "CM1")
    assert_select ".pupil-unit-title[href=?]", eleve_unit_path(optional), text: /☆ Facultatif/
  end

  test "class and notion menus keep the selected grade when switching views" do
    import("MATH", "CI", "M-CI-C01")
    import("MATH", "CM2", "M-CM2-C05")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CM2-C05")
    other_grade = CurriculumUnit.find_by!(code: "M-CI-C01")

    get eleve_root_path(matiere: "MATH", classe: "CM2")
    assert_select 'select[name="classe"] option', count: 6
    assert_select 'select[name="classe"] option[selected][value="CM2"]'
    assert_select ".pupil-unit-title[href=?]", eleve_unit_path(unit)
    assert_select ".pupil-unit-title[href=?]", eleve_unit_path(other_grade), count: 0
    assert_select 'a[href=?]', eleve_root_path(matiere: "MATH", classe: "CM2", vue: "notion"), text: "Par notion"

    get eleve_root_path(matiere: "MATH", classe: "CM2", vue: "notion", notion: unit.domain)
    assert_select 'select[name="notion"] option[selected][value=?]', unit.domain
    assert_select 'input[type="hidden"][name="classe"][value="CM2"]'
    assert_select 'a[href=?]', eleve_root_path(matiere: "MATH", classe: "CM2"), text: "Par classe"
    assert_equal "CI", child.reload.grade
  end

  test "reading CI keeps its authored typography, cases, riddles and handwritten cards" do
    %w[R-CI-D03 R-CI-T04 R-CI-D13 R-CI-D02].each { |code| import("READ", "CI", code) }
    child = login_child

    open_card(child, "R-CI-D03-E05")
    assert_select ".pupil-reading .framed-word", "bol"
    assert_select ".pupil-reading .reading-case", count: 6
    assert_select ".pupil-reading .reading-case small", text: "2"

    open_card(child, "R-CI-T04-E03")
    assert_select ".pupil-reading .reading-cases .reading-case", count: 4
    assert_select ".pupil-reading .reading-case .weight-bold"
    assert_select ".pupil-exercise [data-speak-text]", /Où vois-tu ce mot dans la phrase/

    reading = open_card(child, "R-CI-D13-E01")
    assert_select ".pupil-exercise [data-speak-text]", /On joue avec des graines dans des trous/
    reading.update!(exercise: Exercise.find_by!(code: "R-CI-D13-E06"))
    get practice_eleve_unit_path(reading.curriculum_unit)
    assert_select ".pupil-statement [data-speak-text]", /Tu paies ma course en voiture/
    assert_select ".pupil-statement [data-speak]", count: 1
    assert_select ".pupil-fieldset legend [data-speak]", count: 2

    open_card(child, "R-CI-D02-E03")
    assert_select ".pupil-choices label", count: 4 do |labels|
      assert_equal ["Carte 1", "Carte 2", "Carte 3", "Carte 4"], labels.map { |label| label.text.squish }
    end
    assert_select ".pupil-choices label .pupil-tile", count: 4
    assert_select ".pupil-choices label .pupil-visually-hidden", count: 4
  end

  test "reading illustrations retain their legends and fit in the html budget" do
    import("READ", "CE1", "R-CE1-T04")
    import("READ", "CM1", "R-CM1-T05")
    import("READ", "CM2", "R-CM2-T03")
    child = login_child
    open_card(child, "R-CE1-T04-E01")
    assert_operator response.body.bytesize, :<, 400_000
    assert_select ".pupil-reading", count: 0
    assert_select ".pupil-board img", count: 1 do |images|
      %w[A B C D].each { |letter| assert_includes images.first["alt"], "Bol #{letter}" }
      assert_includes images.first["alt"], "Un grain dessiné représente une graine."
      svg = svg_from(images.first)
      assert_equal 2, svg.xpath("//*[local-name()='symbol']").size
      refute_match(/Valider/i, svg.text)
    end

    post eleve_theme_path, params: { theme: "dark" }
    open_card(child, "R-CM1-T05-E01")
    assert_operator response.body.bytesize, :<, 400_000
    assert_select ".pupil-reading", count: 0
    assert_select "[data-speak-text]", text: /Pour quelle étape/, count: 1
    assert_select ".pupil-board img", count: 1 do |images|
      assert_equal "#f5f5f5", svg_from(images.first).xpath("//*[local-name()='text']").find { |label| label.text == "Modèle" }["fill"]
    end

    open_card(child, "R-CM2-T03-E01")
    assert_select ".pupil-reading", count: 0
    assert_select ".pupil-board img[alt*='Ordre de visite']"
  end

  test "an upper reading level uses the sealed analogue and its matching illustration" do
    import("READ", "CE1", "R-CE1-T04")
    child = login_child
    study = open_card(child, "R-CE1-T04-E01")
    exercise = study.exercise
    assert_select ".pupil-board img[alt*='Prends le bol A.']"
    study.update!(phase: "demonstration", errors_count: 3)
    post advance_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token }
    assert_equal exercise.id, study.reload.exercise_id
    assert_equal "R-CE1-T04-E01-V0055", study.presented_exercise.payload.fetch("code")
    assert study.analogue?
    follow_redirect!
    assert_select ".pupil-board img[alt*='Prends le bol D.']"
    field = study.presented_exercise.payload.dig("interaction", "fields", 0)
    answer = study.presented_exercise.payload.dig("correction", "controls", 0, "reference")
    post answer_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token,
      answer: { field.fetch("id") => field.fetch("options").index(answer) } }
    assert_equal "summary", study.reload.phase
  end

  test "all seven illustrated reading units keep a single reading region under 400 KB" do
    child = login_child
    post eleve_theme_path, params: { theme: "dark" }
    %w[R-CE1-T04 R-CE2-T03 R-CM1-C10 R-CM1-T04 R-CM1-T05 R-CM1-T09 R-CM2-T03].each do |code|
      import("READ", code.split("-")[1], code)
      unit = CurriculumUnit.find_by!(code: code)
      exercises = MekaV2::Pupil::Programme.exercises(unit)
      assert_equal 6, exercises.size
      study = child.studies.create!(curriculum_unit: unit, exercise: exercises.first, seen_ids: [exercises.first.id])
      exercises.each do |exercise|
        study.update!(exercise: exercise)
        get practice_eleve_unit_path(unit)
        assert_response :success
        assert_operator response.body.bytesize, :<, 400_000, exercise.code
        assert_select ".pupil-reading", count: 0
        assert_select ".pupil-board img", count: 1 do |images|
          if code == "R-CM1-T09"
            titles = svg_from(images.first).css("text").select { |node| node.text.match?(/\A(?:Dessin [AB]|Résultat)\z/) }
            assert_not_empty titles
            assert titles.all? { |node| node["fill"] == "#f5f5f5" }
          end
        end
        assert_select ".pupil-statement [data-speak]", count: 1
        assert_select "[data-speak-text]", text: "À toi", count: 0
        assert_select "[data-speak-text]", text: exercise.payload.dig("steps", 0, "prompt"), count: 1
      end
    end
  end

  test "the compass keeps its halo and a safe sequence of moves in both themes" do
    import("MATH", "CM1", "M-CM1-G03")
    child = login_child
    study = open_card(child, "M-CM1-G03-ARC1")
    unit = study.curriculum_unit
    position = nil
    %w[light dark].each do |theme|
      post eleve_theme_path, params: { theme: theme }
      get practice_eleve_unit_path(unit)
      assert_select "[data-pupil-table]:not([data-pupil-fallback])", count: 0
      assert_select ".pupil-board img" do |images|
        labels = svg_from(images.first).xpath("//*[local-name()='text' and contains(@style, 'paint-order: stroke')]").map(&:text)
        assert_equal ["A", "B", "6 cm"].sort, labels.sort
      end
      assert_select ".pupil-gestures form" do |forms|
        control = forms.find { |form| form.at_css('button[aria-label="Ouvrir le compas à 6 cm"]') }
        assert_equal "6 cm", control.text.squish
        position = control.at_css("input[name=position]")["value"]
        refute_match(/Valider|Corrigé/, forms.map(&:text).join)
      end
    end

    post gesture_eleve_unit_path(unit), params: { turn: study.turn_token, position: position }
    assert_equal ["p2:#{position}"], study.reload.observations
    follow_redirect!
    assert_select ".pupil-gestures button", "Piquer en A"
    assert_select ".pupil-gestures button", "Piquer en B"
    get eleve_unit_path(unit)
    assert_select ".pupil-board img"
    assert_select ".pupil-course-copy", text: /Trois segments ferment un triangle/
  end

  test "a partial result preserves the correct field and persists exactly one turn per token" do
    import("MATH", "CE2", "M-CE2-G02")
    child = login_child
    study = open_card(child, "M-CE2-G02-PARTAGER1")
    unit = study.curriculum_unit
    assert_select '.pupil-gestures button[aria-label="Marquer la graduation 2"]', "2"
    assert_select "[data-pupil-table][data-pupil-fallback]", count: 1
    refute MekaV2::Pupil::StudyFlow.new(study).binary?

    token = study.turn_token
    assert_difference "Pupil::Turn.count", 1 do
      post answer_eleve_unit_path(unit), params: { turn: token, answer: { milieu: "2", moitie: "3" } }
    end
    follow_redirect!
    assert_select ".pupil-fieldset input[name='answer[milieu]'][value='2']"
    assert_select ".pupil-fieldset input[name='answer[moitie]'][value]", count: 0
    assert_select ".pupil-field-result[data-verdict=juste]", "Juste"
    assert_select ".pupil-field-result[data-verdict=incorrect]", "À revoir"
    turn = study.turns.sole
    assert_equal "PARTIEL", turn.verdict_deterministe
    assert_equal({ "milieu" => "juste", "moitie" => "incorrect" }, turn.field_verdicts)
    assert_equal({ "milieu" => "2", "moitie" => "3" }, turn.submitted_answer)
    assert_includes turn.outils_disponibles, "Marquer la graduation 2"
    assert_no_difference "Pupil::Turn.count" do
      post answer_eleve_unit_path(unit), params: { turn: token, answer: { milieu: "2", moitie: "2" } }
    end

    post answer_eleve_unit_path(unit), params: { turn: study.reload.turn_token, answer: { milieu: "2", moitie: "2" } }
    assert_equal "summary", study.reload.phase
    assert_no_difference "Pupil::Turn.count" do
      post advance_eleve_unit_path(unit), params: { turn: study.turn_token }
    end
    assert_equal "exercise", study.reload.phase
  end

  test "public theme and access forms preserve the child's settings after an error" do
    post eleve_theme_path, params: { theme: "dark" }, headers: { "Referer" => eleve_login_url }
    assert_redirected_to eleve_login_url
    follow_redirect!
    assert_select "html[data-pupil-theme=dark]"
    post eleve_connexion_path, params: { email: "conserve@example.test", password: "erroné" }
    assert_response :unprocessable_entity
    assert_select ".pupil-access-error[role=alert]"
    assert_select "input[name=email][value='conserve@example.test']"
    post eleve_inscription_path, params: { consent: "1", account: {
      email: "invalide@example.test", password: PASSWORD, password_confirmation: "erroné" } }
    assert_response :unprocessable_entity
    assert_select "input[name=consent][checked]"
  end

  test "entering an exercise without a study returns to the course" do
    import("READ", "CI", "R-CI-D03")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "R-CI-D03")
    get practice_eleve_unit_path(unit)
    assert_redirected_to eleve_unit_path(unit)
    assert_empty child.studies
    unit.lessons.first.update!(worked_examples: [{ "problem" => "Quel mot vois-tu ?", "steps" => ["Relis la phrase."] }])
    follow_redirect!
    assert_select "h2", text: "Un exemple guidé", count: 0
    refute_includes response.body, "Garder sous les yeux la page entière et tous les choix."
  end

  test "the tutor projects the labels of native thinking boards and reading typography" do
    import("CT", "CI", "CT-CI-C01")
    %w[R-CI-D03 R-CI-D08 R-CI-D12 R-CI-F03 R-CI-T04].each { |code| import("READ", "CI", code) }
    expected = {
      "CI-CT-DISCS" => /Image 1.*Une mangue/,
      "R-CI-D03-E03" => /\[encadré: joue\]/,
      "R-CI-D08-E04" => /\[encadré: L’\]/,
      "R-CI-D12-E02" => /bou\[coupure\]ton/,
      "R-CI-F03-E06" => /\[encadré: nos\].*\[souligné: vos\]/,
      "R-CI-T04-E04" => /\[normal: nourrit\].*\[gras: cinq\]/
    }
    expected.each do |code, pattern|
      exercise = Exercise.find_by!(code: code)
      study = Pupil::Study.new(exercise: exercise)
      task = MekaV2::Pupil::Task.new(exercise)
      context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light").call(
        answer: nil, result: {}, repere: nil, mode: :hint, threshold: 3)
      assert_match pattern, context.fetch(:visible_context), code
      refute_match(/<\/?(?:span|u|br)\b/, context.fetch(:visible_context), code)
    end
  end

  test "a visual exercise retains the table for accessibility, recovery and the text tutor" do
    import("MATH", "CE1", "M-CE1-G01")
    study = open_card(login_child, "M-CE1-G01-CHEMIN1")
    task = MekaV2::Pupil::Task.new(study.exercise)
    description = task.table_coverage(task.support).description
    assert_select ".pupil-board img[alt=?]", description
    assert_select "[data-pupil-table][data-pupil-fallback] table", count: 1
    assert_includes response.body, "<noscript>"
    context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light").call(
      answer: nil, result: {}, repere: nil, mode: :hint, threshold: 3)
    assert_includes context.fetch(:visible_context), description
    assert_includes context.fetch(:visible_context), "Portée des chemins"
  end

  test "the compass accepts valid points only and never grades a gesture" do
    import("MATH", "CE2", "M-CE2-G05")
    study = open_card(login_child, "M-CE2-G05-COMPAS1")
    position = css_select(".pupil-gesture-point input[name=position]").first["value"]
    token = study.turn_token
    path = gesture_eleve_unit_path(study.curriculum_unit)
    assert_no_difference "Pupil::Turn.count" do
      [["5"], ["5", "400"], ["-1", "0"], ["5", "5", "0"], ["a", "b"]].each do |point|
        post path, params: { position: position, turn: token, coordinates: point }
        assert_empty study.reload.observations
        assert_equal token, study.turn_token
      end
      post path, params: { position: position, turn: token, coordinates: %w[5 5] }
      assert_equal ["p2:#{position}:5:5"], study.reload.observations
      follow_redirect!
      assert_select ".pupil-gestures button[aria-label='Ouvrir d’un carreau']"
      assert_select ".pupil-gestures button", text: /Vérifier|Valider|Corriger|Indice/, count: 0
    end
  end

  test "a native guided example uses its own measurements and drawing or stays hidden" do
    import("MATH", "CE2", "M-CE2-G04")
    import("CT", "CI", "CT-CI-C02")
    login_child
    get eleve_unit_path(CurriculumUnit.find_by!(code: "M-CE2-G04"))
    assert_select ".pupil-example [data-speak]", count: 1
    assert_select ".pupil-example [data-speak-text]", minimum: 3
    assert_select ".pupil-example .pupil-board img", count: 1
    get eleve_unit_path(CurriculumUnit.find_by!(code: "CT-CI-C02"))
    assert_response :success
    assert_select ".pupil-example", count: 0
  end

  test "the tutor adapter receives the public grid and contextual turn history" do
    import("MATH", "CI", "M-CI-N02")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CI-N02")
    exercise = unit.exercises.find { |entry| entry.payload.dig("source", "support", "type") == "grille" }
    study = child.studies.create!(curriculum_unit: unit, exercise: exercise, seen_ids: [exercise.id])
    received = []
    adapter = Class.new do
      define_singleton_method(:name) { "KoniBenchTestAdapter" }
      define_method(:initialize) { |**context| received << context }
      define_method(:call) { ["Observe les cases."] }
    end
    flow = MekaV2::Pupil::StudyFlow.new(study, tutor: MekaV2::Tutor.new(adapter: adapter))
    task = MekaV2::Pupil::Task.new(exercise)
    wrong = task.fields.to_h do |field|
      [field.fetch("id"), field.fetch("options").find { |option| option != exercise.payload.dig("correction", "controls", 0, "reference") } || "987"]
    end

    flow.submit(study.turn_token, wrong, gestures: %w[move reveal])
    flow.submit(study.reload.turn_token, wrong, repere: "support")
    context = received.last
    assert_equal "CI", context.fetch(:grade)
    assert_match(/ans/, context.fetch(:age_cible))
    assert_match(/Grille de \d+ colonnes et \d+ lignes.*cases/m, context.fetch(:visible_context))
    assert_equal "FAUX", context.fetch(:verdict_deterministe)
    assert_equal wrong, context.fetch(:submitted_answer)
    assert_equal %w[move], context.fetch(:gestures)
    assert_equal 2, context.fetch(:numero_erreur)
    assert_includes context.fetch(:outils_disponibles), "Observer la planche"
    assert_equal 1, context.fetch(:historique_tours).size
    assert_equal exercise.code, context.fetch(:exercise_code)
    assert_equal unit.code, context.fetch(:unit_code)
    assert_equal "MATH", context.fetch(:subject)
    assert_equal "ouvert_maths", context.fetch(:format_exercice)
    assert_equal({}, context.fetch(:reasons))
    refute_includes context.keys, :exercise
    refute_includes context.keys, :correction
    assert_equal "koni_bench_test_adapter", study.turns.order(:turn_index).last.tutor_adapter
    assert_equal ["Observe les cases."], study.turns.order(:turn_index).last.tutor_messages
  end

  private

  def open_card(child, code)
    exercise = Exercise.find_by!(code: code)
    unit = exercise.curriculum_unit
    study = child.studies.create!(curriculum_unit: unit, exercise: exercise, seen_ids: [exercise.id])
    get practice_eleve_unit_path(unit)
    assert_response :success
    study
  end

  def svg_from(image)
    header, data = image["src"].split(",", 2)
    Nokogiri::XML(header.end_with?(";base64") ? Base64.decode64(data) : URI::RFC2396_PARSER.unescape(data))
  end

  def import(subject, grade, lot)
    User.create!(name: "Scellement local", email: "eleve-import@example.test", password: PASSWORD, role: "admin") unless User.exists?(role: "admin")
    MekaV2::Importer.new(subject: subject, grade: grade, lot: lot).run!
  end

  def login_child
    family = Pupil::Family.create!(email: "essai-cahier@example.test", consented_at: Time.current, password: PASSWORD)
    child = family.profiles.create!(nickname: "Ada", grade: "CI")
    post eleve_connexion_path, params: { email: family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    child
  end

  def answer_for(exercise, wrong: false)
    controls = exercise.payload.dig("correction", "controls").index_by { |control| control.fetch("field") }
    exercise.payload.dig("interaction", "fields").to_h do |field|
      id = field.fetch("id")
      answer = controls.fetch(id).fetch("reference")
      opts = field.fetch("options")
      index = opts.index(answer)
      [id, (wrong ? (index + 1) % opts.size : index).to_s]
    end
  end
end
