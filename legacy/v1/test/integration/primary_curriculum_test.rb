require "test_helper"
require "tmpdir"

class PrimaryCurriculumTest < ActionDispatch::IntegrationTest
  setup do
    @root = Pathname(Dir.mktmpdir)
    @manifest = @root.join("programme/primaire/graphe.json")
    @graph = {}
    grade = GradeLevel.create!(code: "CI", name: "CI")
    subjects = PrimaryCurriculumImporter::SUBJECTS
    subjects.each_value { |code, _| Subject.create!(code: code, name: code) }
    CiCurriculumImporter::UNITS.each do |entry|
      code = entry[:code]
      chapter = grade.chapters.find_or_create_by!(code: entry[:chapter], subject: Subject.find_by!(code: entry[:subject])) { |c| c.name = c.code }
      notion = chapter.notions.create!(code: code, name: code)
      notion.curriculum_unit_versions.create!(title: code, version_number: 1, course: "Cours", exercises: "Exos", assessment: "Bilan")
      id = "CI-#{code}"
      @graph[id] = {id: id, classe: "CI", matiere: subjects.key(subjects.values.find { |s| s.first == entry[:subject] }),
        title: code, prerequis: [], passerelles: [], debloque: [], invariant: "Ancien acquis", transfert: "Méthode"}
    end
    @grades = PrimaryCurriculumImporter::CLASSES
    @grades.each_cons(2) do |prior, g|
      subjects.each do |m, (_, prefix)|
        short = "#{prefix}01"
        id = "#{g}-#{short}"
        pre = "#{prior}-#{short}"
        @graph.fetch(pre)[:debloque] << id
        dir = "programme/primaire/#{g}/#{m}/#{short}"
        base = @root.join(dir)
        base.mkpath
        cards = %w[PRAC IND RET ASMT-A ASMT-B].map do |role|
          {code: "#{g}-#{m}-01-#{role}-01", type: "Comparer", scene: "Jetons #{role}", consigne: "Combien ?",
            reponse: "Deux", outil: "jetons", erreur: "Confusion", relance: "Montre chaque jeton."}
        end
        if m == "MATH"
          cards.first.merge!(modalite_app: "saisie_clavier", option_cahier_disponible: false, difficulte_kumon: 1,
            relances_progressives: ["Montre chaque jeton.", "Utilise deux rangées.", "Compte un premier groupe de deux."],
            approches: {rampe_kumon: {nom: "Rampe progressive Kumon", usage: "Remédiation",
              paliers: [{palier: 1, objectif: "Isoler", micro_exercice: "Repère les jetons.", attendu: "Deux"}]}})
        end
        cards.first.merge!(scene_visible: "Mot à compléter", audio_adulte: "le bateau", scene: "Dictée le bateau") if m == "READ"
        if m == "READ"
          cards[1].merge!(masquer_apres_lecture: true, consigne: "Lis. Cache le texte. Combien ?",
            oral: ["Lis.", "Cache le texte.", "Combien ?"])
        end
        if m == "CT"
          cards.first.merge!(scene: "Le tirage puis le résultat", consigne: "Prédiction puis vérification",
            etapes: [{scene: "Un sac fermé", consigne: "Que prévois-tu ?"},
              {scene: "Trois billes sont sorties", consigne: "Que constates-tu ?"}])
        end
        n = {id: id, title: "Comparer des jetons", prerequis: [pre], invariant: "Une paire", methode: "Former des paires",
          institutionnalisation: "Mettons en mots.", transfert: "Acquis", sources: ["Guide"]}
        base.join("unite.json").write(n.merge(exercices: cards).to_json)
        CiCurriculumImporter::FILES.each do |section, filename|
          body = section == :course ? "Test" : cards.pluck(:code).join("\n")
          base.join(filename).write("# #{short} · #{body}")
        end
        @graph[id] = n.merge(dossier: dir, classe: g, matiere: m, outils: ["jetons"], passerelles: [], debloque: [],
          empreintes: base.children.to_h { |file| [file.basename.to_s, Digest::SHA256.file(file).hexdigest] })
      end
    end
    write_manifest
  end

  teardown { FileUtils.remove_entry(@root) if @root&.directory? }

  def write_manifest
    @manifest.write({schema: 1, classes: @grades, matieres: {MATH: "Calcul", READ: "Lire", CT: "Raisonner"},
      ordre: @graph.keys, unites: @graph}.to_json)
  end

  def import
    PrimaryCurriculumImporter.new(source_root: @root).run!
  end

  test "replay, review status, prerequisites, protected assessments and admin navigation" do
    assert_difference("Exercise.count", 75) { @receipt = import }
    assert_equal 15, Mission.where(status: "draft").count
    assert_equal 15, Exercise.where(split: "train").count
    assert_equal 60, Exercise.where(split: "bilan").count
    assert_nil Exercise.find_by!(code: "CE1-READ-01-IND-01").metadata["hint"]
    dictation = Exercise.find_by!(code: "CP2-READ-01-PRAC-01")
    assert_equal "Mot à compléter", dictation.prompt_text
    assert_equal "le bateau", dictation.metadata.dig("fiche", "audio_adulte")
    refute_includes dictation.tool_scene_spec.to_json, "bateau"
    memory = Exercise.find_by!(code: "CP2-READ-01-IND-01").tool_scene_spec
    assert memory.fetch("mask_after_reading")
    assert_equal "Lis. Cache le texte.", memory.dig("state", "question")
    assert_equal "Combien ?", memory.fetch("recall_question")
    prediction = Exercise.find_by!(code: "CP2-CT-01-PRAC-01")
    assert_equal "Un sac fermé", prediction.prompt_text
    assert_equal "Que prévois-tu ?", prediction.metadata.fetch("consigne")
    assert_equal "Trois billes sont sorties", prediction.tool_scene_spec.dig("next_state", "texte")
    refute_includes prediction.tool_scene_spec.fetch("state").to_json, "billes"
    refute_includes prediction.tool_scene_spec.to_json, "Deux"
    assert_includes prediction.exercise_versions.last.prompt_text, "Que constates-tu ?"
    assert_equal 0, ExerciseVersion.where(is_final: true).count
    assert_no_difference(["Mission.count", "Notion.count", "Exercise.count", "ExerciseVersion.count", "ImportBatch.count"]) do
      assert_equal @receipt.id, import.id
    end
    viewer = User.create!(name: "Observateur", email: "obs@example.invalid", role: "viewer", code: "OBS-G", password: "password123")
    post login_path, params: {email: viewer.email, password: "password123"}
    get admin_knowledge_path(unite: "CE1-READ") # invalid ID
    assert_response :not_found
    get admin_knowledge_path(unite: "CE1-L01", classe: "CM2")
    assert_response :success
    assert_select "input[name='q'], select[name='matiere'], .knowledge-search, .knowledge-results", 0
    assert_select ".knowledge-focus", /CP2-L01/
    assert_select ".knowledge-focus", /CE2-L01/
    assert_select "[data-knowledge-admin] script[type='application/json']", 1 do |scripts|
      projection = JSON.parse(scripts.first.text)
      assert_equal "CE1-L01", projection.fetch("selected")
      assert_equal @graph.keys.sort, projection.fetch("nodes").keys.sort
      assert_equal ["CP2-L01"], projection.dig("nodes", "CE1-L01", "prerequis")
      assert_equal "", projection.fetch("grade")
      refute projection.key?("matches")
      refute_includes scripts.first.text, "le bateau"
    end
    get admin_knowledge_path(classe: "CP2", matiere: "READ", q: "introuvable")
    assert_response :success
    map = JSON.parse(css_select("[data-knowledge-admin] script").first.text)
    assert_equal "CP2", map.fetch("grade")
    assert_equal "CP2-M01", map.fetch("selected")
    assert_equal @graph.keys.sort, map.fetch("nodes").keys.sort
    notion = Notion.find_by!(code: "CE1-L01")
    get admin_notion_path(notion, from: "catalogue", section: "scenes")
    assert_response :success
    assert_select "[data-tool-scene]", count: 5
    get admin_notion_path(notion, from: "catalogue", section: "entrainement")
    assert_select ".training-exercises-table tbody", count: 1
  end

  test "modified last document rolls the whole import back" do
    @root.join("programme/primaire/CM2/CT/PC01/03_evaluations.md").write("Texte modifié")
    assert_no_difference(["GradeLevel.count","Mission.count","Exercise.count","CurriculumUnitVersion.count"]) do
      assert_raises(ArgumentError) { import }
    end
  end

  test "a revision rejects a modified first year anchor without writing anything" do
    import
    @graph["CI-M01"][:invariant] = "Autre invariant"
    write_manifest
    assert_no_difference(["Mission.count", "ExerciseVersion.count", "ImportBatch.count"]) do
      error = assert_raises(ArgumentError) { import }
      assert_match(/hors périmètre/, error.message)
    end
  end

  test "an incomplete second screen blocks import" do
    file = @manifest.dirname.join("CM2/CT/PC01/unite.json")
    body = JSON.parse(file.read)
    body.fetch("exercices").first.fetch("etapes").last.delete("consigne")
    file.write(body.to_json)
    @graph["CM2-PC01"][:empreintes]["unite.json"] = Digest::SHA256.file(file).hexdigest
    write_manifest
    assert_no_difference(["Mission.count", "ExerciseVersion.count", "ImportBatch.count"]) do
      error = assert_raises(ArgumentError) { import }
      assert_match(/Volets incomplets/, error.message)
    end
  end

  test "cycle is rejected" do
    @graph["CP2-L01"][:prerequis] << "CM2-L01"
    write_manifest
    assert_raises(ArgumentError) { import }
  end

  test "grade challenges and recall links are accessible from the knowledge map" do
    path = @manifest.dirname.join("CM2/DEFI.md")
    path.write("# Test de partage\n\nUn problème avec trois sachets.")
    @graph["CM2-M01"].merge!(defi_id: "CM2-M01", defi: {texte: path.read, unites: ["CM2-M01"]},
      rappels: [{id: "CE2-M01", usage: "Reprendre les groupements."}])
    write_manifest
    import
    viewer = User.create!(name: "Observateur", email: "carte@example.invalid", role: "viewer", code: "OBS-G2", password: "password123")
    post login_path, params: {email: viewer.email, password: "password123"}
    get admin_knowledge_path(unite: "CM2-M01", classe: "CM2")
    assert_response :success
    assert_select "details .curriculum-document", /trois sachets/
    assert_select "section", /Reprendre les groupements/
    map = JSON.parse(css_select("[data-knowledge-admin] script").first.text)
    assert_equal "CM2", map.fetch("grade")
    assert_equal "CM2-M01", map.fetch("selected")
    assert_equal "CE2-M01", map.dig("nodes", "CM2-M01", "rappels", 0, "id")
    refute map.dig("nodes", "CM2-M01").key?("defi")
    get admin_exercise_path(Exercise.find_by!(code: "CP2-READ-01-PRAC-01"))
    assert_response :success
    assert_select "details", /le bateau/
    assert_select "[data-tool-scene]" do |frames|
      refute_includes frames.first["data-tool-scene"], "bateau"
    end
    get admin_exercise_path(Exercise.find_by!(code: "CP2-MATH-01-PRAC-01"))
    assert_response :success
    assert_select ".badge", /saisie_clavier/
    assert_select ".badge", /Option cahier \+ photo : Non/
    assert_select ".badge", /Palier Kumon 1\/5/
    assert_select "details", /Rampe progressive Kumon/
    path.write("Contenu modifié")
    assert_raises(ArgumentError) { import }
  end
end
