require "test_helper"
require_relative "../support/pupil_voice_helpers"
require_relative "../support/reader_fixture"

class EleveAstraTest < ActionDispatch::IntegrationTest
  include PupilVoiceHelpers
  include ReaderFixture
  PASSWORD = "Essai local des planches 2026"

  setup do
    User.create!(name: "Essai local", email: "adulte-astra@example.test", password: PASSWORD, role: "admin")
    @family = Pupil::Family.create!(email: "famille-astra@example.test", consented_at: Time.current, password: PASSWORD)
    @child = @family.profiles.create!(nickname: "Mari", grade: "CI", auto_read: false)
    post eleve_connexion_path, params: { email: @family.email, password: PASSWORD }
    post eleve_select_profile_path(@child)
  end

  test "parent lists school levels in order and names within the class, and the pupil icon is local" do
    [["Zina", "CE1"], ["Jo", "CM2"], ["Sali", "CP2"], ["Awa", "CE1"]].each do |nickname, grade|
      @family.profiles.create!(nickname: nickname, grade: grade)
    end
    post eleve_parent_access_path, params: { password: PASSWORD }
    follow_redirect!
    assert_equal %w[Mari Sali Awa Zina Jo], css_select(".pupil-parent-profile summary strong").map { |n| n.text.split.first }.take(5)
    assert_select "link[rel=icon][href='/meka-lab-icon.png']"
    assert Rails.public_path.join("meka-lab-icon.png").file?
  end

  test "the first estimate is an ungraded record and may differ from the correct comparison" do
    study = open_sheet("M-CE1-M05", "M-CE1-M05-TAILLE1")
    submit(study, idee: "1", ecart: "2")
    assert_equal ["estimation:B"], study.observations
    assert_empty study.turns
    follow_redirect!
    assert_select ".pupil-measurement", text: /Mon estimation · B · 2 m.*Mesure obtenue · 17 cm/m
    assert_select "input[name='answer[idee]']", count: 2
    assert_select "input[name='answer[idee]'][checked]", count: 0
    assert_select "input[name='answer[ecart]']", count: 1
    submit(study, idee: "0", ecart: "2 cm")
    assert_equal "summary", study.phase
    assert_equal "A", study.last_submission.submitted_answer["idee"]
    assert_equal 0, study.errors_count
    assert_equal ["estimation:B"], study.observations
    assert_equal 1, study.turns.count
  end

  test "feedback after measurement addresses the comparison or difference, never the first guess" do
    study = open_sheet("M-CE1-M05", "M-CE1-M05-TAILLE1")
    submit(study, idee: "0")
    submit(study, idee: "1", ecart: "2")
    assert_equal "idee", study.focus_field
    assert_match(/chaque idée à la mesure/, study.last_submission.tutor_messages.join)
    submit(study, idee: "0", ecart: "3")
    assert_equal "ecart", study.focus_field
    assert_match(/écart/, study.last_submission.tutor_messages.join)
    assert_equal ["estimation:A"], study.observations
    submit(study, idee: "0", ecart: "2")
    assert_equal "summary", study.phase
    assert_equal 2, study.errors_count
  end

  test "the original local clock hides the numerical trial only while searching for a start or end time" do
    study = open_sheet("M-CE2-M05", "M-CE2-M05-INSTANT1", reader: true)
    tool = -> { JSON.parse(css_select("[data-local-tool]").sole["data-local-tool"]) }
    assert tool.call.fetch("dial_only")
    assert_equal %w[h min s], css_select(".pupil-answer-unit").map(&:text)
    submit(study, heures: "1", minutes: "1 min", secondes: "1")
    follow_redirect!
    refute tool.call.fetch("dial_only")
    assert_equal 1, study.errors_count
    assert_select "input[name='answer[minutes]'][value='1']"
    assert_equal "1 min", study.last_submission.submitted_answer["minutes"]
    study.curriculum_unit.exercises.each do |exercise|
      settings = MekaV2::Pupil::Task.new(exercise).local_tool
      assert_equal exercise.code.include?("INSTANT"), settings.fetch(:dial_only)
    end
  end

  test "legacy reader compass trials are bounded, have their own undo history and never submit an answer" do
    study = open_sheet("M-CM2-G14", "M-CM2-G14-LIMITE1", reader: true)
    path = gesture_eleve_unit_path(study.curriculum_unit)
    assert_select ".pupil-field-hint", text: "Écris ici la longueur que tu as trouvée."
    position = css_select(".pupil-gesture-point input[name=position]").sole["value"]
    token = study.turn_token
    assert_select ".pupil-gestures button", text: /cercle/, count: 0
    assert_no_difference "Pupil::Turn.count" do
      [[], ["0"], ["61"], ["6", "7"]].each do |values|
        post path, params: { turn: token, position: position, coordinates: values }
        assert_equal token, study.reload.turn_token
        assert_empty study.observations
      end
      post path, params: { turn: token, position: position, coordinates: ["5"] }, xhr: true
      assert_response :success
      assert_select "[data-grading-form]", count: 0
      assert_select ".pupil-gestures button", text: /Tracer le cercle en [AB]/, count: 2
      assert_select "figcaption", text: /Distance AB 5 cm.*A 3 cm.*B 4 cm/
      assert_equal ["p2:#{position}:5"], study.reload.observations
      assert_select ".pupil-gestures input[name=turn]" do |tokens|
        assert_equal [study.turn_token], tokens.pluck("value").uniq
      end
      task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
      context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light")
        .call(answer: nil, result: {}, repere: nil, mode: nil, threshold: 4)
      assert_includes context[:visible_context], "Distance AB 5 cm"
      assert_equal ["Tracer la base · Base en cm 5"], context[:gestures]
      post path, params: { turn: study.turn_token, position: position, coordinates: ["5"] }, xhr: true
      assert_select "[role=status]", text: /déjà à cet endroit/
      assert_equal ["p2:#{position}:5"], study.reload.observations
    end
    submit(study, answer_for(study.exercise))
    assert_equal "summary", study.phase
    assert_equal 1, study.turns.count
  end

  test "volume conversions show the editable conversion grid, separate from the graded answer" do
    study = open_sheet("M-CM1-M08", "M-CM1-M08-MIL1")
    %w[MIL1 MIL2].each do |suffix|
      study.update!(exercise: study.curriculum_unit.exercises.find_by!(code: "M-CM1-M08-#{suffix}"))
      get practice_eleve_unit_path(study.curriculum_unit)
      assert_select ".math-rack", text: /m³.*dm³.*cm³/m
      assert_select ".math-rack input[name^=answer]", count: 0
      assert_select ".pupil-gestures, .pupil-drawing, [data-inline-board], [data-grading-form] table", count: 0
      assert_select "form[data-grading-form] input[name='answer[mesure]']", count: 1
    end
  end

  test "the rounding convention and both return operations reach the pupil and the text tutor" do
    units = %w[M-CM1-C05 M-CM1-C01].to_h { |key| [key, import(key)] }
    [["M-CM1-C05-PASSER1", 3], ["M-CM1-C05-RELIER2", 2], ["M-CM1-C01-RETOUR1", 1]].each do |code, seed|
      unit = units.fetch(code.rpartition("-").first)
      ex = unit.exercises.find_by!(code: code)
      variant = MekaV2::Pupil::SealedVariant.new(ex).resolve(seed)
      assert_equal "#{code}-V#{seed}", variant.dig("payload", "code")
      study = @child.studies.find_or_initialize_by(curriculum_unit: unit)
      study.update!(exercise: ex, analogue: true, resolved_variant: variant, seen_ids: [ex.id])
      get practice_eleve_unit_path(unit)
      assert_response :success
      assert_select ".pupil-exercise table, .pupil-exercise img.pupil-drawing", count: 0
      task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
      support = MekaV2::Pupil::AdaptiveSupport.for(task, study)
      context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light", support: support)
        .call(answer: nil, result: {}, repere: nil, mode: nil, threshold: 4).fetch(:visible_context)
      if code.include?("C05")
        convention = task.support.fetch("rows").first.last
        assert_match(/5 dixièmes/, convention)
        assert_select ".math-givens", text: /#{Regexp.escape(convention)}/
        assert_includes context, convention
      else
        assert_select "[data-local-tool]", count: 1
        %w[A B].zip(variant.dig("payload", "source", "support", "rows", 0).last(2)).each do |key, expression|
          assert_select ".pupil-option", text: "#{key} · #{expression}"
          assert_includes context, "#{key} · #{expression}"
        end
      end
    end
  end

  test "the rendered unit and the form agree for a length, area, angle, price, percentage and mixed measurements" do
    [
      ["M-CM1-P09-HEURES1", "distance", "km", "8 km"],
      ["M-CM1-M05-OBL2", "aire", "dm²", "18 dm²"],
      ["M-CM1-G02-LIR1", "angle", "°", "40°"],
      ["M-CM2-N01-LIRE1", "montant", "FCFA", "42 000 000 FCFA"],
      ["M-CM2-N03-CENT1", "taux", "%", "30 %"],
      ["M-CM1-P05-RUBAN2", "second", "m", "6,0 m"]
    ].each do |code, key, unit, value|
      study = open_sheet(code.split("-").first(3).join("-"), code)
      assert_select "input[name='answer[#{key}]'][aria-describedby~='answer_#{key}_unit']"
      assert_select "span#answer_#{key}_unit", unit
      answers = answer_for(study.exercise)
      submit(study, answers.merge(key => "#{value} #{unit}"))
      assert_predicate study.completed_ids, :empty?
      submit(study, answers.merge(key => value))
      assert_equal "summary", study.phase, code
      assert_equal "JUSTE", study.last_submission.verdict_deterministe, code
    end
  end

  test "the public order retains the signed value and the tutor reads the same order" do
    study = open_sheet("R-CE1-L02", "R-CE1-L02-E01")
    options = css_select("label.pupil-option")
    labels = options.map { |option| option.text.squish }
    assert_equal labels.sort, labels
    values = study.exercise.payload.dig("interaction", "fields", 0, "options")
    refute_equal values, labels
    options.each { |option| assert_equal option.text.squish, values.fetch(option.at_css("input")["value"].to_i) }
    task = MekaV2::Pupil::Task.new(study.exercise)
    context = MekaV2::Pupil::TurnContext.new(study, task, theme: "dark")
      .call(answer: nil, result: {}, repere: nil, mode: nil, threshold: 3)
    assert_includes context[:visible_context], labels.join("\n")
    submit(study, response: options.first.at_css("input")["value"])
    assert_equal "summary", study.phase
  end

  test "the second guided listening example has its own clips and signed links, without a transcript or graded form" do
    with_local_text_tts(true) do
      unit = import("R-CI-L02")
      get eleve_unit_path(unit, exemple: 2)
      assert_response :success
      assert_select ".pupil-example nav a[aria-current=page]", "2"
      assert_select ".pupil-example [data-kind=space]", count: 4
      assert_select ".pupil-example input, .pupil-example form", count: 0
      example = MekaV2::Pupil::ReadingExample.new(unit.lessons.first, 1)
      assert_equal example.clips.size, css_select(".pupil-example [data-stimulus]").size
      example.clips.each { |clip| refute_includes response.body, MekaV2::Pupil::Voice.transcript(clip) }
      url = css_select(".pupil-example [data-stimulus]").first["data-stimulus"]
      get url.split("?").first
      assert_response :not_found
      get url.sub("exemples/2", "exemples/1")
      assert_response :not_found
      get url.sub(%r{ecouter/\d+}, "ecouter/999")
      assert_response :not_found
      other = @family.profiles.create!(grade: "CI", nickname: "Binta")
      post eleve_select_profile_path(other)
      get url
      assert_response :not_found
    end
  end

  test "when the prescribed reading seed is absent the same checked card supplies support, sound and correction" do
    with_local_text_tts(true) do
      study = open_sheet("R-CP2-C01", "R-CP2-C01-E01")
      target = study.exercise
      assert_equal 64, target.template_defaults.fetch("analogue_seed")
      retry_data = MekaV2::Pupil::Analogue.resolve(target)
      assert_equal retry_data, MekaV2::Pupil::Analogue.resolve(target)
      assert_equal 218, retry_data.dig("template_defaults", "reference_seed")
      start_retry(study)
      assert_equal retry_data, study.resolved_variant
      current = study.presented_exercise
      assert_equal "R-CP2-C01-E01-V0218", current.payload.fetch("code")
      refute_equal target.provenance.fetch("blind_id"), current.provenance.fetch("blind_id")
      refute_equal target.payload, current.payload
      assert_equal Meka::Exercise.digest(current.payload), current.revision
      follow_redirect!
      clips = MekaV2::Pupil::Voice.clips(current)
      assert_equal 9, clips.size
      assert_select "[data-stimulus]", count: clips.size
      clips.each { |clip| refute_includes response.body, MekaV2::Pupil::Voice.transcript(clip) }
      submit(study, answer_for(current))
      assert_equal "summary", study.phase
      assert_equal target.revision, target.reload.revision
      with_local_text_tts(false) { assert_nil MekaV2::Pupil::Analogue.resolve(target) }
    end
  end

  test "the skip link never repeats a spoken word from the listening choices" do
    with_local_text_tts(true) do
      study = open_sheet("R-CE2-C07", "R-CE2-C07-E05")
      start_retry(study)
      follow_redirect!
      assert_select 'a.pupil-skip[href="#contenu"]'
      assert_select "main#contenu"
      clips = MekaV2::Pupil::Voice.clips(study.presented_exercise)
      assert_equal 5, clips.size
      clips.each { |clip| refute_includes response.body, MekaV2::Pupil::Voice.transcript(clip) }
    end
  end

  test "an unavailable grid switches to paper and never asks the pupil to click an absent drawing" do
    ["M-CM2-G01-PIED1", "M-CM2-G06-PLIAGE1", "M-CM1-N03-PLI1", "M-CM1-N04-COUPE1"].each do |code|
      unit = import(code.rpartition("-").first)
      task = MekaV2::Pupil::Task.new(unit.exercises.find_by!(code: code))
      empty = MekaV2::Pupil::ReaderBoard::EMPTY
      shown = empty.merge("drawings" => ["illustration"])
      fallback = [*task.steps_for(empty).pluck("prompt"), task.drawing_note(empty)].compact.join(" ")
      assert_includes fallback, "papier"
      refute_includes fallback, "à l’écran"
      assert_equal task.steps, task.steps_for(shown)
      assert_includes task.drawing_note(shown), "réponds sous le dessin" if code.include?("CM1")
    end
  end

  test "rounding landmarks keep both bounds hidden and agree with the tutor across attempts" do
    study = open_sheet("M-CM2-N06", "M-CM2-N06-DIX1")
    2.times do |attempt|
      if attempt.positive?
        start_retry(study)
        follow_redirect!
      end
      task = MekaV2::Pupil::Task.new(study.presented_exercise)
      measurement = task.support.fetch("rows").first.first
      assert_select ".math-landmarks", count: 1 do |landmarks|
        assert_equal "Avant ? < Nombre #{measurement} < Après ?", landmarks.first.text.squish
      end
      assert_select ".math-axis, .math-givens", count: 0
      support = MekaV2::Pupil::AdaptiveSupport.for(task, study)
      assert_select "[data-scratchpad], .pupil-draft, [data-draft-clear]", count: 0
      assert_select "[data-grading-form]", count: 1 do
        assert_select "input[name='answer[mesure]']", count: 1
        assert_select "input[type=submit][value='Vérifier']", count: 1
      end
      context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light", support: support)
        .call(answer: nil, result: {}, repere: nil, mode: nil, threshold: 3)
      assert_includes context[:visible_context], "Pas de la graduation"
      assert_includes context[:visible_context], measurement
      assert_includes context[:visible_context], support.description
      refute_match(/brouillon/i, [context[:visible_context], context[:outils_disponibles]].join)
    end
    submit(study, answer_for(study.presented_exercise))
    assert_equal "summary", study.phase
  end

  test "calculation paper and conversion grids replace empty source cells without losing givens or disturbing other subjects" do
    open_sheet("M-CE2-M01", "M-CE2-M01-SYMBOLE1")
    assert_select ".worksheet-question", text: /Quelle unité.*140 \?/
    assert_select ".worksheet-scene", text: /Vérifie dans le tableau/, count: 0
    assert_select ".math-rack", text: /km.*hm.*dam.*dm.*cm.*mm/m
    assert_select "[data-pupil-table], .pupil-board", count: 0
    open_sheet("M-CE1-C10", "M-CE1-C10-COMPARER1")
    assert_equal ["(42 − 16) + 5", "42 − (16 + 5)"], css_select(".math-givens dd").map { |cell| cell.text.squish }
    open_sheet("M-CM2-N01", "M-CM2-N01-BUDGET2")
    assert_select ".math-givens dd", count: 4
    [["M-CE2-C01", "M-CE2-C01-CONTROLE1"], ["M-CE2-C03", "M-CE2-C03-AJOUT1"],
      ["R-CE1-L02", "R-CE1-L02-E01"], ["CT-CE1-O02", "CE1-CT-CROSSINGA"]].each do |unit, ref|
      open_sheet(unit, ref)
      assert_select ".pupil-paper-note, [data-scratchpad]", count: 0
      assert_select "[data-grading-form]", count: 1
      assert_select ".math-givens", text: /Vérification A/ if ref.include?("CONTROLE")
    end
  end

  test "maths hints name the physical tools and keep mental calculations mental" do
    ["M-CE1-N03-VALEUR1", "M-CM2-C04-SUITE1", "M-CM2-C09-LETTRE1"].each do |code|
      unit = import(code.rpartition("-").first)
      card = unit.exercises.find_by!(code: code)
      family = card.possible_errors.find { |f| f.strategy["hints"].any? { |hint| hint.include?("brouillon") } }
      original = family.strategy.deep_dup
      index = original["hints"].index { |hint| hint.include?("brouillon") }
      messages = MekaV2::Tutor.new.call(exercise: card, mode: :hint, field: Array(family.applies_when).first,
        numero_erreur: index + 1)
      refute_match(/brouillon/, messages.join)
      assert_match(code.include?("C04") ? /en tête/ : /cahier ou sur ton ardoise/, messages.join)
      assert_equal original, family.reload.strategy
    end
  end

  test "the workshop roster has two axes and preserves the exact data of both attempts" do
    study = open_sheet("R-CE2-T02", "R-CE2-T02-E03")
    2.times do |attempt|
      if attempt.positive?
        start_retry(study)
        assert study.resolved_variant.present?
        follow_redirect!
      end
      source = study.presented_exercise.payload.dig("source", "support", "text")
      assert_select ".pupil-reading", count: 0
      assert_select "table.notebook-table", count: 1 do
        assert_select "th[scope=col]", count: 4
        assert_select "th[scope=row]", count: 3
        rows = css_select("tr").map { |tr| tr.css("th,td").map { |cell| cell.text.squish }.join(" · ") }
        assert_equal source, [css_select("caption").sole.text.squish, *rows].join("\n")
      end
    end
  end

  test "the SVG reader fallback preserves all positions for the pupil and tutor if the SVG cannot be loaded" do
    {
      "R-CE1-T04" => "Bol B · graine · graine · graine",
      "R-CE2-T03" => "En haut, de gauche à droite · les tomates · les oignons",
      "R-CM1-C10" => "Plan A. Vers le fond. En haut, de gauche à droite · Préau · Cour",
      "R-CM1-T04" => "Repère A vers Repère B",
      "R-CM1-T05" => "fleur · case vide · case vide",
      "R-CM1-T09" => "bateau · fleur",
      "R-CM2-T03" => "Cour vers Kiosque"
    }.each do |code, description|
      study = open_sheet(code, "#{code}-E01", reader: true)
      assert_select ".pupil-board img", count: 1 do |images|
        assert_includes images.first["alt"], description, code
      end
      assert_select ".pupil-example-figure", count: 0
      card = study.exercise.dup
      card.provenance = card.provenance.except("blind_id")
      task = MekaV2::Pupil::Task.new(card)
      backup = task.board(theme: "light")
      assert_empty backup.fetch("drawings")
      assert backup["reading_figure"], code
      assert_includes backup.fetch("reading_alts").sole, description
      context = MekaV2::Pupil::TurnContext.new(study, task, theme: "dark").call(
        mode: :hint, answer: nil, result: {}, repere: nil, threshold: 3)
      assert_includes context[:visible_context], description
      assert_includes context[:visible_context], task.support.fetch("text")
    end
  end

  test "maths and thinking prefer the prescribed peer, then use the exact reader edition of that peer" do
    [["M-CM1-G03", "M-CM1-G03-COI1"], ["CT-CE1-O02", "CE1-CT-CROSSINGA"]].each do |unit, ref|
      study = open_sheet(unit, ref)
      original = study.exercise
      peer = Exercise.find(original.paired_exercise.id)
      start_retry(study)
      assert_equal peer.id, study.exercise_id
      assert_nil study.resolved_variant
      study.update!(exercise: original, analogue: false, seen_ids: [original.id, peer.id])
      start_retry(study)
      assert_equal peer.id, study.exercise_id
      retry_card = study.presented_exercise
      refute_equal peer.revision, retry_card.revision
      route = MekaV2::SealedReader.exercise_route(retry_card)
      refute_equal MekaV2::SealedReader.exercise_route(peer), route
      assert_match %r{/variants/[1-6]/[1-3]\z}, route if unit.start_with?("M-")
      follow_redirect!
      assert_response :success
      assert_select "form[data-grading-form]", count: 1
      assert_select ".notebook-material.worksheet", count: 1
      assert_includes response.body, retry_card.payload.dig("steps", 0, "scene").split.first
      submit(study, answer_for(retry_card))
      assert_equal "summary", study.phase
      assert_equal [original.id, peer.id].sort, study.completed_ids.sort
      unsafe = peer.dup
      unsafe.provenance = peer.provenance.merge("revision" => "wrong")
      assert_nil MekaV2::Pupil::Analogue.resolve(unsafe)
    end
  end

  test "a second failed analogue falls back to an unseen exercise and then review" do
    study = open_sheet("R-CE1-L02", "R-CE1-L02-E01")
    first = study.exercise_id
    study.update!(analogue: true)
    start_retry(study)
    refute_equal first, study.exercise_id
    assert_nil study.resolved_variant
    study.update!(seen_ids: study.curriculum_unit.exercises.ids)
    start_retry(study)
    assert_equal "review", study.phase
  end

  test "guided arithmetic presents the original alternatives and counts intervals from the first mark" do
    subtraction = import("M-CE1-C02")
    get eleve_unit_path(subtraction, exemple: 2)
    assert_response :success
    assert_select ".pupil-example", text: /La case □ représente le résultat/
    assert_equal ["□ + 76 = 400", "400 + 76 = □"], css_select(".pupil-example-tokens span").map(&:text)

    tenths = import("M-CE2-N08")
    [[2, 2, 10], [3, 4, 20]].each do |number, start, ticks|
      get eleve_unit_path(tenths, exemple: number)
      assert_response :success
      tool = JSON.parse(css_select(".pupil-example [data-local-tool]").sole["data-local-tool"])
      assert_equal [start, ticks], tool.values_at("start", "tenths")
      assert_select ".pupil-example [data-pupil-table]", text: /Reproduis la droite sur papier/
      assert_select ".pupil-example form", count: 0
    end
  end

  test "the three unordered CE1 variants keep either answer order but narrate actions chronologically" do
    exercise = import("R-CE1-C02").exercises.find_by!(code: "R-CE1-C02-E05")
    revised = MekaV2::CatalogueEditions.for_unit("R-CE1-C02").any? { |row| row.edition == "coeur_609_c" }
    {
      3 => ["a écrit son prénom", "a tracé un rond"],
      20 => ["a partagé le pain", "a goûté le riz"],
      87 => ["a joué aux billes", "a couru dans la cour"]
    }.each do |seed, expected|
      sample = exercise.dup
      sample.assign_attributes(MekaV2::Pupil::SealedVariant.new(exercise).resolve(seed))
      correction = sample.payload.fetch("correction")
      key = correction.fetch("controls").sole
      actions = key.fetch("reference")
      steps = correction.fetch("steps").join(" ")
      chronological = actions.sort_by { |action| steps.index(action) }
      assert_equal expected, chronological
      assert_equal (revised ? expected : expected.reverse), actions
      [expected, expected.reverse].each do |order|
        assert_equal "juste", MekaV2::Pupil::Grading.grade(sample.payload, key["field"] => order)[:status]
      end
      shown = MekaV2::Tutor.new.call(exercise: sample, field: nil, mode: :demonstration, numero_erreur: 3)
      assert_equal "« #{chronological.join(' » et « ')} ».", shown.last
    end
  end

  test "the legacy CI drawing paths remain available before the browser module loads" do
    %w[R-CI-T02 R-CI-D02].each do |unit|
      open_sheet(unit, "#{unit}-E01", reader: true)
      tiles = css_select(".pupil-tile")
      assert tiles.any?
      tiles.each do |tile|
        image = tile.at_css("img")
        assert image
        assert_match %r{\Adata:image/svg\+xml;base64,}, image["src"]
        picture = Nokogiri::XML(Base64.strict_decode64(image["src"].split(",").last))
        assert_equal "svg", picture.root.name
        assert_empty picture.xpath("//*[local-name()='script' or local-name()='foreignObject']")
      end
    end
  end

  test "phoneme-only letter cards stay gated even with numbered options" do
    with_local_text_tts(true) do
      %w[R-CI-D04 R-CI-D05].each do |code|
        unit = import(code)
        refute MekaV2::Pupil::Programme.units.exists?(id: unit.id)
        unit.exercises.each do |exercise|
          task = MekaV2::Pupil::Task.new(exercise)
          assert task.audio_blocked?
          next unless %w[R-CI-D04-E02 R-CI-D04-E05 R-CI-D05-E03].include?(exercise.code)

          letters = exercise.payload.dig("source", "support", "text").split(" · ")
          options = task.fields.sole
          assert_equal letters.each_with_index.map { |letter, i| "Case #{i + 1} · #{letter}" },
            options["options"].each_index.map { |i| task.option_label(options, i) }
        end
      end
    end
  end

  test "speech interprets land units only in the two area lessons" do
    %w[M-CM1-M03 M-CM2-M04 M-CM1-M01].each do |code|
      unit = import(code)
      get eleve_unit_path(unit)
      assert_response :success
      assert_select "main[data-pupil-area]", count: code == "M-CM1-M01" ? 0 : 1
    end
  end

  private

  def import(code)
    prefix, grade = code.split("-")
    subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(prefix)
    MekaV2::Importer.new(subject: subject, grade: grade, lot: code).run!
    CurriculumUnit.find_by!(code: code)
  end

  def open_sheet(code, reference, reader: false)
    unit = import(code)
    exercise = unit.exercises.find_by!(code: reference)
    unbound_reader_card(exercise) if reader
    study = @child.studies.create!(exercise: exercise, curriculum_unit: unit, seen_ids: [exercise.id])
    get practice_eleve_unit_path(unit)
    assert_response :success
    study
  end

  def start_retry(study)
    study.update!(phase: "demonstration", errors_count: 3)
    post advance_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token }
    assert_response :see_other
    study.reload
  end

  def submit(study, answers)
    post answer_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token, answer: answers }
    assert_response :see_other
    study.reload
  end

  def answer_for(exercise)
    fields = exercise.payload.dig("interaction", "fields").index_by { |field| field.fetch("id") }
    exercise.payload.dig("correction", "controls").to_h do |control|
      id, value = control.fetch_values("field", "reference")
      options = fields.fetch(id).fetch("options")
      [id, options.any? ? options.index(value).to_s : value.to_s]
    end
  end
end
