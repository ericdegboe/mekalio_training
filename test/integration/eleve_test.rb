require "test_helper"
require_relative "../support/pupil_voice_helpers"

class EleveTest < ActionDispatch::IntegrationTest
  include PupilVoiceHelpers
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
    assert_select "select[data-choose-grade]", count: 7 do |fields|
      fields.each { |field| assert_equal MekaV2::Pupil::Navigation::GRADES.values, field.css("option").map(&:text) }
    end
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
    with_local_text_tts(false) do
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
  end

  test "protected French listening serves a real WAV for the current turn only" do
    skip "Requires macOS say" unless File.executable?(MekaV2::Pupil::Voice::SAY)
    child = login_child
    with_local_text_tts(true) do
      %w[R-CI-T03 R-CI-L01 R-CP2-C01].each do |code|
        import("READ", code.split("-")[1], code)
        unit = CurriculumUnit.find_by!(code: code)
        post start_eleve_unit_path(unit)
        assert_redirected_to practice_eleve_unit_path(unit)
        follow_redirect!
        assert_response :success
        study = child.studies.find_by!(curriculum_unit: unit)
        task = MekaV2::Pupil::Task.new(study.exercise)
        assert_equal "#{code}-E01", study.exercise.code
        refute task.audio_blocked?
        assert_select "[data-stimulus]", count: task.clips.size
        assert_select ".pupil-reading", count: 0
        assert_select ".pupil-option", count: task.fields.sum { |f| f["options"].size }
        context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light").call(
          answer: nil, result: {}, repere: nil, mode: :guide, threshold: 3)
        assert_includes context[:outils_disponibles], "Écouter"
        assert_includes context[:visible_context], task.steps.first["prompt"]
        task.clips.each_with_index do |clip, slot|
          text = MekaV2::Pupil::Voice.transcript(clip)
          refute_includes CGI.unescapeHTML(response.body), text
          refute_includes context[:visible_context], text
          assert_select "[data-stimulus=?]", stimulus_eleve_unit_path(unit, slot: slot, tour: study.turn_token), count: 1
        end
        token = study.turn_token
        path = stimulus_eleve_unit_path(unit, slot: 0)
        get path
        assert_response :not_found
        get path, params: { tour: "autre-tour" }
        assert_response :not_found
        get stimulus_eleve_unit_path(unit, slot: task.clips.size, tour: token)
        assert_response :not_found
        get path, params: { tour: token }
        assert_response :success
        assert_equal "audio/wav", response.media_type
        assert_includes response.headers["Cache-Control"], "no-store"
        refute_includes request.filtered_path, token
        assert MekaV2::Pupil::Voice.wav_with_samples?(response.body)
        assert_equal token, study.reload.turn_token
        post answer_eleve_unit_path(unit), params: { turn: token, answer: task.fields.to_h { |field| [field["id"], "0"] } }
        assert_redirected_to practice_eleve_unit_path(unit)
        refute_equal token, study.reload.turn_token
        get path, params: { tour: token }
        assert_response :not_found
      end
    end
  end

  test "the local text switch never opens a phoneme or its audio route" do
    import("READ", "CI", "R-CI-P01")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "R-CI-P01")
    with_local_text_tts(true) do
      post start_eleve_unit_path(unit)
      assert_response :not_found
      get stimulus_eleve_unit_path(unit, slot: 0, tour: "inexistant")
      assert_response :not_found
      assert_raises(ActiveRecord::RecordNotFound) { MekaV2::Pupil::StudyFlow.start(child, unit) }
      assert_empty child.studies
    end
  end

  test "CI listening retries keep the exact scene order and direction of each illustrated choice" do
    expected = {
      "R-CI-C02-E04" => %w[suite-bol-sac-tomate suite-bol-tomate-sac suite-tomate-sac-bol suite-sac-tomate-bol],
      "R-CI-L01-E02" => %w[court-jardin dort-jardin boit-jardin mange-jardin],
      "R-CI-L01-E03" => %w[sac-decor-cour mangue-decor-cour banane-decor-cour bol-decor-cour],
      "R-CI-L01-E04" => %w[dort-terrasse boit-terrasse mange-terrasse court-terrasse],
      "R-CI-L01-E05" => %w[sac-decor-cour banane-decor-cour bol-decor-cour mangue-decor-cour],
      "R-CI-L01-E06" => %w[sac-decor-cour banane-decor-cour bol-decor-cour mangue-decor-cour mange dort-natte boit court],
      "R-CI-L02-E01" => %w[ballon-sous-banc ballon-sous-table ballon-sur-banc ballon-sur-table],
      "R-CI-L02-E02" => %w[ballon-dehors-panier ballon-dehors-boite ballon-dedans-panier ballon-dedans-boite],
      "R-CI-L02-E03" => %w[ballon-derriere-sac ballon-derriere-seau ballon-devant-sac ballon-devant-seau],
      "R-CI-L02-E04" => %w[ballon-a-cote-sacs ballon-a-cote-seaux ballon-entre-sacs ballon-entre-seaux],
      "R-CI-L02-E05" => %w[ballon-derriere-sac ballon-derriere-seau ballon-devant-sac ballon-devant-seau],
      "R-CI-L02-E06" => %w[ballon-sur-banc ballon-sous-banc ballon-sur-table ballon-sous-table
        mangue-derriere-sac mangue-devant-seau mangue-derriere-seau mangue-devant-sac],
      "R-CI-T03-E01" => %w[pose-bol pose-sac leve-bol leve-sac],
      "R-CI-T03-E02" => %w[ouvre-cahier ferme-cahier ouvre-boite ferme-boite],
      "R-CI-T03-E03" => %w[montre-mangue cache-mangue montre-ballon cache-ballon],
      "R-CI-T03-E04" => %w[entoure-banane entoure-tomate colorie-banane colorie-tomate],
      "R-CI-T03-E05" => %w[pose-bol pose-sac pose-cahier leve-bol leve-sac leve-cahier],
      "R-CI-T03-E06" => %w[cache leve montre pose bol ballon mangue cahier]
    }
    %w[R-CI-C02 R-CI-L01 R-CI-L02 R-CI-T03].each { |code| import("READ", "CI", code) }
    child = login_child
    with_local_text_tts(true) do
      expected.each do |code, ids|
        exercise = Exercise.find_by!(code: code)
        unit = exercise.curriculum_unit
        study = child.studies.find_or_initialize_by(curriculum_unit: unit)
        study.update!(exercise: exercise, seen_ids: [exercise.id], phase: "demonstration", errors_count: 3,
          resolved_variant: nil, analogue: false)
        post advance_eleve_unit_path(unit), params: { turn: study.turn_token }
        follow_redirect!
        assert_response :success
        assert study.reload.resolved_variant, code
        assert_select ".pupil-tile img.reading-satin", count: ids.size do |images|
          assert_equal ids.map { |id| eleve_artwork_path(id) }, images.pluck("src"), code
          assert_equal ids.map { |id| { "leve" => "up", "pose" => "down" }.fetch(id.split("-").first, "") },
            images.map { |img| img.parent["data-direction"] }, code
        end
      end
    end
  end

  test "listening retries retain the story and all four private audio options" do
    child = login_child
    with_local_text_tts(true) do
      %w[R-CE1-C09 R-CE2-C07].each do |code|
        import("READ", code.split("-")[1], code)
        study = open_card(child, "#{code}-E03")
        2.times do |i|
          if i == 1
            exercise = study.curriculum_unit.exercises.find_by!(code: "#{code}-E04")
            study.update!(exercise: exercise, seen_ids: [exercise.id], resolved_variant: nil, analogue: false)
          end
          study.update!(phase: "demonstration", errors_count: 3)
          post advance_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token }
          follow_redirect!
          assert_response :success
          assert study.reload.resolved_variant
          task = MekaV2::Pupil::Task.new(study.presented_exercise)
          assert_equal %w[story response_1 response_2 response_3 response_4], task.clips.pluck("field_id")
          assert_select ".pupil-stimuli [data-stimulus]", count: 1
          assert_select ".pupil-audio-option [data-stimulus]", count: 4
          task.clips.each do |clip|
            refute_includes CGI.unescapeHTML(response.body), MekaV2::Pupil::Voice.transcript(clip)
          end
        end
      end
    end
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

  test "an empty bowl is observed without marking objects, and zero is still an answer" do
    import("MATH", "CI", "M-CI-N03")
    study = open_card(login_child, "M-CI-N03-BOL")
    unit = study.curriculum_unit
    assert_select ".pupil-statement h2", "Quel chiffre indique le nombre de noix ?"
    assert_select 'img.pupil-empty-bowl[alt="Un bol vide"][src=?]', eleve_artwork_path("bol-noix-vide")
    assert_select "[data-pupil-native-board], [data-pupil-table], .pupil-gestures", count: 0
    assert_select ".pupil-field-hint", "Écris un chiffre dans la case."
    assert_select 'form[data-grading-form] input[inputmode=numeric]:not([value])', count: 1
    assert_select 'input[type=submit][value="Vérifier"]', count: 1
    task = MekaV2::Pupil::Task.new(study.exercise)
    context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light").call(
      answer: nil, result: {}, repere: nil, mode: :guide, threshold: 3)
    assert_includes context[:visible_context], "Un bol vide"
    refute_includes context[:visible_context], "Grille"
    refute_includes context[:outils_disponibles], "Marque chaque objet une fois."
    assert_equal "incorrect", MekaV2::Pupil::Grading.grade(study.exercise.payload, { "digit" => "1" })[:status]
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { digit: "0" } }
    assert_redirected_to practice_eleve_unit_path(unit)
    assert_equal "summary", study.reload.phase

    post advance_eleve_unit_path(unit), params: { turn: study.turn_token }
    assert_equal "M-CI-N03-PAGNE", study.reload.exercise.code
    follow_redirect!
    assert_select ".pupil-empty-bowl", count: 0
    assert_select "[data-pupil-native-board] [data-controller=exercise-material]", count: 1
  end

  test "the word cards and tutor describe number inputs without changing the lesson" do
    import("MATH", "CI", "M-CI-N03")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CI-N03")
    study = child.studies.build(curriculum_unit: unit)
    %w[BOITES CHAMPS].each do |suffix|
      exercise = unit.exercises.find_by!(code: "M-CI-N03-#{suffix}")
      study.update!(exercise: exercise, seen_ids: [exercise.id])
      get practice_eleve_unit_path(unit)
      assert_response :success
      task = MekaV2::Pupil::Task.new(study.exercise)
      source = study.exercise.lesson.autonomy_contract.fetch("tools")
      instruction = "Écris un chiffre pour chaque mot."
      assert_equal instruction, task.native_board.dig("autonomy", "tools", "read_words")
      assert_select '.pupil-response input[inputmode="numeric"]', count: 2
      context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light").call(
        answer: nil, result: {}, repere: nil, mode: :guide, threshold: 3)
      assert_includes context[:outils_disponibles], instruction
      assert_equal "Lis les mots et choisis leurs chiffres.", source.fetch("read_words")
    end
  end

  test "empty collections are identified by the drawing and never by the expected answer" do
    import("MATH", "CI", "M-CI-N03")
    exercise = Exercise.find_by!(code: "M-CI-N03-BOL")
    grid = exercise.payload.dig("source", "support")
    [nil, [[0, 0]]].each do |squares|
      grid["squares"] = squares
      refute MekaV2::Pupil::Task.new(exercise).empty_bowl?
    end
    %w[NIDS BOUTONS BOITES CHAMPS].each do |name|
      task = MekaV2::Pupil::Task.new(Exercise.find_by!(code: "M-CI-N03-#{name}"))
      assert task.native_board, name
    end
  end

  test "vector cards replace empty legends and retain the request, the letter models and meaningful gaps" do
    %w[R-CI-T02 R-CI-D02 R-CI-D09].each { |code| import("READ", "CI", code) }
    child = login_child
    open_card(child, "R-CI-T02-E06")
    assert_select ".pupil-reading", count: 0
    assert_select ".pupil-statement", /Je veux entendre la consigne/
    assert_select ".pupil-choices .pupil-tile", count: 8
    open_card(child, "R-CI-D02-E06")
    assert_select ".pupil-letter-model [data-exercise-material-target=tile]", count: 2
    assert_select ".pupil-reading", count: 0
    assert_select ".pupil-choices .pupil-tile", count: 8
    open_card(child, "R-CI-D09-E05")
    assert_select ".pupil-reading", /po□/
  end

  test "numbered reading cases preserve the riddle and distinguish finding a word from choosing its number" do
    import("READ", "CI", "R-CI-D07")
    import("READ", "CI", "R-CI-F01")
    child = login_child
    open_card(child, "R-CI-D07-E05")
    assert_select ".pupil-statement h2", "Repère les deux écritures de ce mot."
    assert_select ".pupil-statement", /On me soigne sur ton genou/
    assert_select ".pupil-statement", text: /Touche deux cartes/, count: 0
    assert_select ".pupil-reading .reading-case", count: 4
    assert_select ".pupil-field-hint", "Coche les 2 numéros."
    assert_select ".pupil-option input[type=checkbox]", count: 4
    open_card(child, "R-CI-F01-E01")
    assert_select ".pupil-field-hint", "Choisis le numéro de la case."
    assert_select ".pupil-reading .reading-case", count: 6
    assert_select ".pupil-option input[type=radio]", count: 6
  end

  test "pupil instructions describe the available fields and keep the actual reading question" do
    child = login_child
    [
      ["MATH", "CE1", "M-CE1-C07", "M-CE1-C07-COLONNES1", "Pose le calcul, puis écris le résultat dans la case."],
      ["MATH", "CE1", "M-CE1-C09", "M-CE1-C09-TOURS1", "Pose la division. Combien y a-t-il dans chaque part et combien reste-t-il ?"],
      ["MATH", "CM1", "M-CM1-N01", "M-CM1-N01-TRI1", "Choisis les lettres des cartes dans l’ordre, en commençant par le plus petit nombre."],
      ["MATH", "CE2", "M-CE2-N01", "M-CE2-N01-ECRIRE1", "Choisis les trois étiquettes dans l’ordre pour écrire ce nombre en lettres."],
      ["READ", "CE2", "R-CE2-C01", "R-CE2-C01-E06", "Associe un titre à une précision."],
      ["READ", "CP2", "R-CP2-C02", "R-CP2-C02-E01", "Dans cette histoire, qui agit en premier ?"]
    ].each do |subject, grade, unit, code, question|
      import(subject, grade, unit)
      open_card(child, code)
      assert_select ".pupil-statement h2", question
      assert_select ".pupil-statement", text: /À toi\./, count: 0
      assert_select "[data-grading-form] [type=submit]", count: 1
    end
    assert_select ".pupil-reading", /Au début du jeu/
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

  test "categories retain the optional indicator and hide the suspended oral unit" do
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
    get eleve_root_path(matiere: "READ", classe: "CM1", categorie: optional.domain)
    assert_select ".pupil-unit-title[href=?]", eleve_unit_path(optional), text: /☆ Facultatif/
  end

  test "the active grade belongs to the home page and old notion links stay readable" do
    import("MATH", "CI", "M-CI-C01")
    import("MATH", "CM2", "M-CM2-C05")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CM2-C05")
    other_grade = CurriculumUnit.find_by!(code: "M-CI-C01")

    get eleve_root_path
    assert_response :success
    assert_select "form[action=?][method=post] label[for=classe]", eleve_active_grade_path, text: "Classe active"
    assert_select "select#classe option" do |options|
      assert_equal %w[CI CP2 CE1 CE2 CM1 CM2 tout], options.map { |opt| opt["value"] }
    end
    assert_select "select#classe option[selected][value=CI]", "CI (5–7 ans)"
    assert_select "select#classe option[value=tout]", "Tout le primaire"
    assert_select "#statut", count: 0

    get eleve_root_path(matiere: "MATH")
    assert_response :success
    assert_select ".pupil-tabs, .pupil-unit-title, select", count: 0
    assert_select ".pupil-current", "CI (5–7 ans)"
    assert_select ".pupil-category", count: 1 do
      assert_select "img[src=?]", eleve_artwork_path("categorie-calcul")
      assert_select "strong", "Calcul et opérations"
    end

    get eleve_root_path(matiere: "MATH", classe: "CM2", vue: "notion", notion: unit.domain)
    assert_select "select, [name=categorie]", count: 0
    assert_select ".pupil-subject-back[href=?]", eleve_root_path(matiere: "MATH", classe: "CM2")
    assert_select ".pupil-unit-title[href=?]", eleve_unit_path(unit), text: /1 cours · 6 exercices/
    assert_select ".pupil-unit-title[href=?]", eleve_unit_path(other_grade), count: 0
    assert_select ".pupil-continuity", count: 0

    get eleve_root_path(matiere: "MATH", notion: unit.domain)
    assert_select "select", count: 0
    assert_select ".pupil-unit-title", count: 2
    assert_select ".pupil-continuity", count: 0
    get eleve_root_path(matiere: "MATH", classe: "autre", categorie: "phonological_awareness", statut: "autre")
    assert_select ".pupil-current", "CI (5–7 ans)"
    assert_select "select, [href*='statut=']", count: 0
    assert_select ".pupil-category", count: 1
    assert_equal "CI", child.reload.grade
  end

  test "the six demo classes keep their order, their own progress and the selected class in the list" do
    import("MATH", "CI", "M-CI-N01")
    import("MATH", "CM2", "M-CM2-C05")
    family = Pupil::Family.create!(email: "classes@example.test", consented_at: Time.current, password: PASSWORD)
    classes = %w[CM2 CI CE1 CM1 CP2 CE2].index_with do |grade|
      family.profiles.create!(nickname: "Démo #{grade}", grade: grade)
    end
    navigation_study(classes.fetch("CI"), "M-CI-N01", "mastered", 6)
    recent = navigation_study(classes.fetch("CM2"), "M-CM2-C05", "exercise", 2)
    post eleve_active_grade_path, params: { classe: "CI" }
    assert_redirected_to eleve_login_path
    post eleve_connexion_path, params: { email: family.email, password: PASSWORD }
    post eleve_active_grade_path, params: { classe: "CI" }
    assert_redirected_to eleve_root_path
    follow_redirect!
    assert_select "h1", "Choisis ta classe"
    assert_select ".pupil-profile-card strong" do |labels|
      assert_equal MekaV2::Pupil::Navigation::GRADES.values, labels.map(&:text)
    end
    refute_includes response.body, "Démo"
    post eleve_select_profile_path(classes.fetch("CP2"))
    classes.each do |grade, child|
      post eleve_active_grade_path, params: { classe: grade }
      assert_redirected_to eleve_root_path
      follow_redirect!
      assert_equal child.id, session[:pupil_profile_id]
      assert_select ".pupil-switch, #statut", count: 0
      refute_includes response.body, "Démo"
      assert_select "select#classe option" do |options|
        assert_equal %w[CI CP2 CE1 CE2 CM1 CM2 tout], options.map { |opt| opt["value"] }
      end
      assert_select "select#classe option[selected][value=?]", grade, count: 1
      assert_select ".pupil-subject progress[value='1']", count: grade == "CI" ? 1 : 0
      assert_select ".pupil-resume a[href=?]", practice_eleve_unit_path(recent.curriculum_unit), count: grade == "CM2" ? 1 : 0
    end
    assert_equal 2, Pupil::Study.where(profile: classes.values).count
    get eleve_parent_path
    assert_select "input[type=password]"
  end

  test "a grade choice follows the same child through subjects without changing family settings" do
    import("MATH", "CI", "M-CI-N01")
    import("MATH", "CP2", "M-CP2-N01")
    child = login_child
    sibling = child.family.profiles.create!(nickname: "Sali", grade: "CP2")
    navigation_study(sibling, "M-CP2-N01", "mastered", 6)
    post eleve_active_grade_path, params: { classe: "CP2" }
    follow_redirect!
    assert_select "select#classe option[selected][value=CP2]"
    assert_select ".pupil-subject progress[value='1']", count: 0
    assert_equal child.id, session[:pupil_profile_id]
    assert_equal "CI", child.reload.grade
    post eleve_theme_path, params: { theme: "dark" }
    %w[MATH READ CT].each do |subject|
      get eleve_root_path(matiere: subject)
      assert_select ".pupil-current", "CP2 (6–8 ans)"
      assert_select "select", count: 0
    end
    get eleve_root_path(matiere: "MATH", categorie: "numbers_and_numeration", classe: "CI")
    assert_select ".pupil-unit-meta", text: "CI (5–7 ans)"
    post eleve_active_grade_path, params: { classe: "autre" }
    assert_response :bad_request
    get eleve_root_path
    assert_select "select#classe option[selected][value=CP2]"
    post eleve_active_grade_path, params: { classe: "tout" }
    follow_redirect!
    assert_select ".pupil-subject progress[value='0'][max='2']"
    post eleve_select_profile_path(sibling)
    follow_redirect!
    assert_select "select#classe option[selected][value=CP2]"
    assert_select ".pupil-subject progress[value='1'][max='1']"
    post eleve_active_grade_path, params: { classe: "CM2" }
    post eleve_parent_access_path, params: { password: PASSWORD }
    patch eleve_profile_path(sibling), params: { profile: { grade: "CE2" } }
    get eleve_root_path
    assert_select "select#classe option[selected][value=CE2]"
  end

  test "all sixteen domain illustrations come from the authenticated satin library" do
    artwork = MekaV2::Pupil::Navigation::ARTWORK
    assert_equal Admin::CatalogueHelper::DOMAIN_LABELS.keys.sort, artwork.keys.sort
    assert_equal 16, artwork.values.uniq.size
    get eleve_artwork_path(artwork.values.first)
    assert_redirected_to eleve_login_path
    login_child
    artwork.each do |domain, slug|
      entry = MekaV2::SatinLibrary.open.asset(slug)
      assert_equal Admin::CatalogueHelper::DOMAIN_LABELS.fetch(domain), entry.fetch("label")
      get eleve_artwork_path(slug)
      assert_response :success
      assert_equal "image/png", response.media_type
      assert_equal 6, response.body.getbyte(25), "RGBA PNG required for #{slug}"
    end
  end

  test "home resumes only the most recent available unfinished study for this child across grades" do
    %w[M-CI-N01 M-CI-N02 M-CP2-N01 R-CI-P01].each do |code|
      import(code.start_with?("M") ? "MATH" : "READ", code.split("-")[1], code)
    end
    child = login_child
    sibling = child.family.profiles.create!(nickname: "Inès", grade: "CI")
    get eleve_root_path
    assert_select ".pupil-resume", count: 0
    assert_select "select#classe", count: 1
    assert_select ".pupil-subject", count: 3

    first = navigation_study(child, "M-CI-N01", "review", 1)
    current = navigation_study(child, "M-CP2-N01", "exercise", 3)
    navigation_study(child, "M-CI-N02", "mastered", 6)
    navigation_study(sibling, "M-CI-N02", "proof", 1)
    navigation_study(child, "R-CI-P01", "exercise", 0)
    %w[exercise proof demonstration summary review].each do |phase|
      current.update!(phase: phase)
      get eleve_root_path
      assert_select ".pupil-resume h2", current.curriculum_unit.title
      assert_select ".pupil-resume .pupil-kicker", "Mathématiques · CP2 · 3 / 6 exercices"
      assert_select ".pupil-resume a[href=?]", practice_eleve_unit_path(current.curriculum_unit), text: "Reprendre", count: 1
      assert_select ".pupil-subject[href=?] .pupil-count", eleve_root_path(matiere: "MATH"), text: "1 / 2 unités acquises"
    end
    first.touch
    get eleve_root_path
    assert_select ".pupil-resume h2", first.curriculum_unit.title
    child.studies.where(id: [first.id, current.id]).update_all(phase: "mastered")
    get eleve_root_path
    assert_select ".pupil-resume", count: 0
    assert_select ".pupil-subject progress[value='2'][max='2']"
  end

  test "former status parameters never hide categories or units, progress and adjacent grades remain visible" do
    %w[M-CI-N01 M-CI-N02 M-CI-N03 M-CI-N04 M-CI-C01 M-CP2-N01 M-CE1-N01].each do |code|
      import("MATH", code.split("-")[1], code)
    end
    child = login_child
    navigation_study(child, "M-CI-N01", "mastered", 6)
    navigation_study(child, "M-CI-N02", "exercise", 3)
    navigation_study(child, "M-CI-N03", "review", 2)
    fresh = CurriculumUnit.find_by!(code: "M-CI-N04")
    domain = fresh.domain
    query = { matiere: "MATH", categorie: domain }
    get eleve_root_path(matiere: "MATH", statut: "a-revoir")
    assert_select ".pupil-category", count: 2
    assert_select ".pupil-category[href=?] .pupil-count", eleve_root_path(query.merge(classe: "CI")), text: "1 / 4 unités acquises"
    assert_select "select, [href*='statut=']", count: 0
    get eleve_root_path(query)
    assert_select ".pupil-unit", count: 4
    assert_select ".pupil-unit-status", text: /3 \/ 6 exercices · En cours/
    assert_select ".pupil-unit-status", text: /6 \/ 6 exercices · Acquise/
    assert_select ".pupil-unit-status", text: /2 \/ 6 exercices · À revoir/
    assert_select ".pupil-unit-status", text: /1 cours · 6 exercices/
    assert_select ".pupil-continuity a[rel=prev]", count: 0
    assert_select ".pupil-continuity a[rel=next][href=?]", eleve_root_path(query.merge(classe: "CP2")), text: /Continuer en CP2 \(6–8 ans\)/

    %w[a-faire a-revoir acquises toutes].each do |status|
      get eleve_root_path(query.merge(statut: status))
      assert_select ".pupil-unit-title", count: 4
      assert_select "select, [href*='statut=']", count: 0
      assert_select ".pupil-category-heading progress[value='1'][max='4']"
    end
    get eleve_root_path(query.merge(classe: "CP2"))
    assert_select ".pupil-unit", count: 1
    assert_select ".pupil-continuity a[rel=prev][href=?]", eleve_root_path(query.merge(classe: "CI"))
    assert_select ".pupil-continuity a[rel=next][href=?]", eleve_root_path(query.merge(classe: "CE1"))
    get eleve_root_path(query.merge(classe: "CP2", statut: "acquises"))
    assert_select ".pupil-unit", count: 1
    assert_select ".pupil-empty", count: 0
    get eleve_root_path(query.merge(classe: "tout"))
    assert_select ".pupil-unit", count: 6
    assert_select ".pupil-continuity", count: 0
    assert_equal "CI", child.reload.grade
  end

  test "courses and practice keep a playable step counter even on a different retry ID" do
    import("MATH", "CI", "M-CI-N02")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CI-N02")
    back = eleve_root_path(matiere: "MATH", categorie: unit.domain, classe: "CI")
    get eleve_unit_path(unit)
    assert_select "main .pupil-surface", count: 1
    assert_select ".pupil-course > .pupil-course-copy", count: 1
    assert_select ".pupil-course > section#exemple", count: 1
    assert_select ".pupil-course > footer:last-child form[action=?]", start_eleve_unit_path(unit)
    assert_select ".pupil-course-progress", "CI (5–7 ans) · 6 exercices"
    assert_select ".pupil-actions .pupil-primary", "Commencer les exercices"
    assert_select ".pupil-heading-back[href=?]", back
    study = navigation_study(child, unit.code, "exercise", 1)
    get eleve_unit_path(unit)
    assert_select ".pupil-course-progress", "CI (5–7 ans) · 1 / 6 exercices faits"
    assert_select ".pupil-actions .pupil-primary", "Reprendre les exercices"
    get practice_eleve_unit_path(unit)
    assert_select ".pupil-heading-back[href=?]", back
    assert_select ".pupil-exercise > [role=progressbar][aria-valuenow='1'][aria-valuemax='6'][aria-valuetext=?]", "Exercice 2 sur 6"
    assert_select ".pupil-series", text: ""
    assert_select ".pupil-retry", count: 0
    assert_select ".pupil-segments [data-step=done]", count: 1
    assert_select ".pupil-segments [data-step=current]", count: 1
    assert_select ".pupil-segments [data-step=remaining]", count: 4
    ids = MekaV2::Pupil::Programme.exercises(unit).ids
    study.update!(analogue: true, exercise_id: ids.last, analogue_for_ids: [ids[1]], seen_ids: [ids.first, ids[1], ids.last])
    get practice_eleve_unit_path(unit)
    assert_select ".pupil-series[aria-valuenow='1'][aria-valuetext=?]", "Exercice 2 sur 6"
    assert_select ".pupil-retry", "Un nouvel essai"
    assert_select ".pupil-segments span:nth-child(2)[data-step=current]"
    study.update!(phase: "summary", completed_ids: [ids.first, ids[1], ids.last], analogue_for_ids: [])
    get practice_eleve_unit_path(unit)
    assert_select ".pupil-summary [role=progressbar][aria-valuenow='3'][aria-valuemax='6']"
    assert_select ".pupil-segments [data-step=done]", count: 3
    assert_select ".pupil-retry, .pupil-segments [data-step=current]", count: 0
    study.update!(analogue: false, phase: "mastered", completed_ids: ids, seen_ids: ids, analogue_for_ids: [])
    get practice_eleve_unit_path(unit)
    assert_select ".pupil-summary [role=progressbar][aria-valuetext=?]", "6 exercices terminés sur 6"
    assert_select ".pupil-segments [data-step=done]", count: 6
    get eleve_unit_path(unit)
    assert_select ".pupil-actions .pupil-primary", "Revoir les exercices"
  end

  test "archived and unplayable cards are excluded consistently from lists, courses and practice" do
    import("READ", "CI", "R-CI-D03")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "R-CI-D03")
    exercises = MekaV2::Pupil::Programme.exercises(unit).to_a
    exercises.first.update_columns(status: "archived")
    exercises.second.update_columns(speech_specs: [{ "stimulus_id" => "test", "ipa" => "/a/" }])
    study = child.studies.create!(curriculum_unit: unit, exercise: exercises.fourth, completed_ids: exercises.first(3).map(&:id),
      seen_ids: exercises.first(4).map(&:id))
    with_local_text_tts(true) do
      get eleve_root_path(matiere: "READ", categorie: unit.domain)
      assert_select ".pupil-unit-status", text: /1 \/ 4 exercices · En cours/
      get eleve_unit_path(unit)
      assert_select ".pupil-course-progress", text: /1 \/ 4 exercices faits/
      get practice_eleve_unit_path(unit)
      assert_select ".pupil-series[aria-valuemax='4'][aria-valuenow='1'][aria-valuetext=?]", "Exercice 2 sur 4"
      assert_select ".pupil-segments span", count: 4
      assert_equal exercises.first(3).map(&:id), study.reload.completed_ids
    end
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
    assert_select ".pupil-course .pupil-example .pupil-board img", count: 1
    get eleve_unit_path(CurriculumUnit.find_by!(code: "CT-CI-C02"))
    assert_response :success
    assert_select ".pupil-example", count: 0
    assert_select ".pupil-course footer .pupil-primary", count: 1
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

  test "a weighing starts empty for the pupil and tutor, including the accessible text" do
    import("MATH", "CE1", "M-CE1-M04")
    child = login_child
    study = open_card(child, "M-CE1-M04-BALANCE1")
    unit = study.curriculum_unit
    task = MekaV2::Pupil::Task.new(study.exercise)
    assert task.weighing?
    assert_select "img[alt*='Poids en grammes, aucun']", count: 1
    refute_includes response.body, "100 g à l’équilibre"
    assert_select "[data-pupil-table]", count: 0
    projection = lambda do
      MekaV2::Pupil::TurnContext.new(study.reload, task, theme: "light").call(
        answer: {}, result: { status: "incorrect" }, repere: "", mode: :hint, threshold: 4).fetch(:visible_context)
    end
    assert_includes projection.call, "Poids en grammes, aucun"
    refute_includes projection.call, "à l’équilibre"
    position = css_select(".pupil-gestures form").find { |f| f.text.include?("Poser 100 g") }.at_css("input[name=position]")["value"]
    post gesture_eleve_unit_path(unit), params: { turn: study.turn_token, position: position }
    follow_redirect!
    assert_select "img[alt*='Poids en grammes, 100.']", count: 1
    assert_includes projection.call, "Poids en grammes, 100."
    refute_includes projection.call, "100 g à l’équilibre"
    unit.exercises.each do |ex|
      card = MekaV2::Pupil::Task.new(ex)
      if ex.code.include?("KILO")
        assert_equal "tableau", card.support["type"]
      else
        assert_nil card.support
      end
    end
  end

  test "an estimate commits before measurement, even without scripts or a drawing" do
    import("MATH", "CE1", "M-CE1-M05")
    child = login_child
    unit = CurriculumUnit.find_by!(code: "M-CE1-M05")
    study = MekaV2::Pupil::StudyFlow.start(child, unit)
    readings = ["17 cm", "7 m", "30 cL", "12 L", "130 g", "23 kg"]
    readings.each_with_index do |reading, i|
      exercise = study.reload.presented_exercise
      choices = exercise.payload.dig("source", "support", "rows", 0)
      assert_equal reading, choices.last
      context = lambda do
        MekaV2::Pupil::TurnContext.new(study, MekaV2::Pupil::Task.new(exercise), theme: "light")
          .call(answer: nil, result: {}, repere: nil, mode: nil, threshold: 4).fetch(:visible_context)
      end
      get practice_eleve_unit_path(unit)
      assert_response :success
      assert_select ".pupil-exercise" do
        assert_select "input[name='answer[idee]']", count: 2
        assert_select "input[name='answer[ecart]']", count: 0
        assert_select "img" do |images|
          images.each { |image| refute_includes svg_from(image).to_xml, reading }
        end
      end
      refute_includes response.body, reading
      refute_includes context.call, reading
      choices.take(2).each { |value| assert_includes response.body, value }
      token = study.turn_token
      index = i % 2
      post answer_eleve_unit_path(unit), params: { turn: token, answer: { idee: index.to_s, ecart: "0" } }
      assert_empty study.reload.turns.where(exercise_id: exercise.id)
      assert_equal ["estimation:#{%w[A B][index]}"], study.observations
      assert_includes context.call, reading
      post answer_eleve_unit_path(unit), params: { turn: token, answer: { idee: (1 - index).to_s } }
      follow_redirect!
      assert_select ".pupil-measurement", text: /#{Regexp.escape(reading)}/
      assert_select "input[name='answer[idee]']", count: 2
      assert_select "input[name='answer[idee]'][checked]", count: 0
      assert_select "input[name='answer[ecart]']", count: 1
      difference = exercise.payload.dig("correction", "controls", 1, "reference")
      post answer_eleve_unit_path(unit), params: { turn: study.reload.turn_token, answer: { idee: index.to_s, ecart: difference.to_s } }
      assert_equal "summary", study.reload.phase
      post advance_eleve_unit_path(unit), params: { turn: study.turn_token }
    end
    assert_equal "mastered", study.reload.phase
  end

  private

  def navigation_study(child, code, phase, done)
    unit = CurriculumUnit.find_by!(code: code)
    ids = MekaV2::Pupil::Programme.exercises(unit).ids
    child.studies.create!(curriculum_unit: unit, exercise_id: ids[done] || ids.last, phase: phase,
      completed_ids: ids.take(done), seen_ids: ids.take(done + 1))
  end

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
