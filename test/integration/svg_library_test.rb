require "test_helper"
require "tmpdir"

class SvgLibraryTest < ActionDispatch::IntegrationTest
  test "the gallery has a single index URL" do
    assert_routing({ method: :get, path: "/admin/bibliotheque-svg" },
      { controller: "admin/svg_library", action: "index" })
    assert_raises(ActionController::RoutingError) { Rails.application.routes.recognize_path("/admin/svg") }
  end

  test "the final collection links sealed reading cards and pairs the capacity variants" do
    user = User.create!(name: "Relecture finale", email: "finition-satinee@example.test", password: "local-test-password")
    post login_path, params: { email: user.email, password: "local-test-password" }
    user.update!(role: "reviewer")

    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [], "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => {
        "1" => { "code" => "R-CM1-T09-E05", "grade" => "CM1", "subject" => "READ", "title" => "Modèle" },
        "2" => { "code" => "R-CM1-T09-E01", "grade" => "CM1", "subject" => "READ", "title" => "Modèle" }
      }
    }

    with_inventory(catalogue, "a" * 64) do
      get admin_satin_asset_path("coeur-lecture")
      assert_response :success
      assert_select ".svg-exercise-links a[href=?]", admin_record_path("exercises", 1), "R-CM1-T09-E05"
      assert_select ".svg-exercise-links a[href=?]", admin_record_path("exercises", 2), count: 0

      get admin_satin_asset_path("pot-mesure-haut", family: "balances-capacites", comparison: "pots-mesure-haut-bas")
      assert_response :success
      assert_select ".svg-comparison-detail img", count: 2 do |images|
        assert_equal %w[pot-mesure-haut pot-mesure-bas].map { |id| admin_satin_asset_image_path(id) },
          images.map { |image| image["src"] }
      end
    end
  end

  test "reviewers can filter deduplicated artwork and follow every exercise link" do
    user = User.create!(name: "Relecture SVG", email: "svg-review@example.test", password: "local-test-password")
    MekaV2::Importer.new(subject: "MATH", grade: "CI", lot: "M-CI-C01").run!
    MekaV2::Importer.new(subject: "MATH", grade: "CP2", lot: "M-CP2-N01").run!
    ci = Exercise.find_by!(code: "M-CI-C01-PLUS1")
    cp2 = Exercise.find_by!(code: "M-CP2-N01-LIRE1")
    post login_path, params: { email: user.email, password: "local-test-password" }
    user.update!(role: "reviewer")

    id = "a" * 64
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT,
      "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [{ "id" => id, "label" => "Bâtonnets", "category" => "schemas", "tone" => "dark",
        "exercises" => [ci.id, cp2.id] }],
      "excluded" => { "standard_ui" => { "check" => 2 }, "review_previews" => 3 },
      "exercises" => {
        ci.id.to_s => { "code" => ci.code, "grade" => "CI", "subject" => "MATH", "title" => "Ajouter" },
        cp2.id.to_s => { "code" => cp2.code, "grade" => "CP2", "subject" => "MATH", "title" => "Paquets de dix" }
      }
    }

    with_inventory(catalogue, id) do
      get admin_svg_library_path(vue: "historique")
      assert_response :success
      assert_select ".svg-card", count: 1
      assert_select ".svg-caption", "2 exercices"
      assert_select ".svg-library a", text: "Historique", count: 0
      assert_select ".svg-inventory-summary span", text: "2 icônes UI masquées (Lucide)"
      assert_select ".svg-inventory-summary span", text: "3 aperçus de relecture et maquettes masqués"
      assert_select ".svg-category[href=?] span", admin_svg_library_path(category: "icones-hors-pack"), "0"

      get admin_svg_library_path(category: "schemas", grade: "CP2", subject: "MATH", q: "batonnets")
      assert_select ".svg-category[aria-current=page]", text: /Schémas & géométrie/
      assert_select "input[name=category][value=schemas]"
      assert_select ".svg-card", count: 1
      assert_select ".svg-caption", "1 exercice"
      assert_select ".svg-paper[data-preview-tone=dark]"
      get admin_svg_library_path(category: "objets", q: "batonnets")
      assert_select ".svg-card", count: 0
      get admin_svg_library_path(grade: "CP2", q: ci.code)
      assert_select ".svg-card", count: 0

      get admin_svg_asset_path(id)
      assert_response :success
      assert_select ".svg-detail-preview[data-preview-tone=dark]"
      [ci, cp2].each do |exercise|
        assert_select ".svg-exercise-links a[href=?]", admin_record_path("exercises", exercise), exercise.code
      end
      get admin_svg_asset_image_path(id)
      assert_response :success
      assert_equal "image/svg+xml", response.media_type
      get admin_svg_asset_path("b" * 64)
      assert_response :not_found
      get admin_svg_asset_image_path("b" * 64)
      assert_response :not_found
    end
  end

  test "the satin collection shows every approved asset on one page and replaces linked library previews" do
    get admin_satin_asset_image_path("portrait-01")
    assert_redirected_to login_path

    user = User.create!(name: "Relecture 3D", email: "satin-review@example.test", password: "local-test-password")
    post login_path, params: { email: user.email, password: "local-test-password" }
    user.update!(role: "reviewer")

    get admin_satin_library_path
    assert_response :success
    assert_select 'nav[aria-label="Vagues de visuels 3D"]', count: 0
    assert_select 'nav[aria-label="Familles de visuels 3D"]', count: 0
    assert_select "#satin-portraits", count: 1
    assert_select "#satin-attributs", count: 1
    assert_select ".svg-card img" do |images|
      expected = MekaV2::SatinLibrary.open.entries.map { |entry| admin_satin_asset_image_path(entry.fetch("id")) }
      assert_equal expected.to_set, images.map { |image| image["src"] }.to_set
    end
    assert_select "#satin-portraits", text: "Portraits"
    assert_select 'section[aria-labelledby="satin-portraits"] .svg-card', count: 16

    get admin_satin_library_path(wave: "vague-8", family: "couvertures-lecture-ci", q: "panier")
    assert_response :success
    assert_select "#satin-portraits", count: 0
    assert_select ".svg-card", count: 2
    %w[rond rectangulaire].each do |shape|
      assert_select ".svg-card img[src=?]", admin_satin_asset_image_path("livre-panier-cadre-#{shape}")
    end
    get admin_satin_library_path(q: "preau", wave: "vague-8")
    assert_select '.svg-card .svg-satin-paper[data-presentation=scene]'

    get admin_satin_asset_image_path("portrait-01")
    assert_response :success
    assert_equal "image/png", response.media_type
    get admin_satin_asset_image_path("inconnu")
    assert_response :not_found

    id = "41a3d5201df2a02db6722ef2c2b80c038f1e173a757c6d56e8d27ba600471a10"
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [{ "id" => id, "label" => "Portrait d’enfant", "category" => "objets", "tone" => "light",
        "exercises" => [1] }],
      "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => { "1" => { "code" => "CT-CI-A01-E01", "grade" => "CI", "subject" => "CT", "title" => "Portrait" } }
    }

    with_inventory(catalogue, id) do
      get admin_svg_library_path(category: "objets")
      assert_response :success
      assert_select ".svg-card img[src=?]", admin_satin_asset_image_path("portrait-01")
      assert_select '.svg-inventory-summary[aria-label="Couverture 3D satinée"]', text: /100% couverts/
      get admin_svg_library_path(category: "objets", coverage: "covered")
      assert_select ".svg-card", count: 1
      get admin_svg_library_path(category: "objets", coverage: "remaining")
      assert_select ".svg-card", count: 0
      get admin_svg_asset_path(id)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_satin_asset_image_path("portrait-01")
      assert_select "a[href=?]", admin_svg_asset_image_path(id), text: "Voir le SVG d’origine"
      assert_select ".svg-exercise-links a", text: "CT-CI-A01-E01"
      get admin_satin_asset_path("portrait-01")
      assert_response :success
      assert_select "a[href=?]", admin_svg_asset_path(id), text: "Exercices liés"
    end
  end

  test "the satin collection keeps state and attribute comparisons together and reuses approved images" do
    user = User.create!(name: "Relecture Vague 2", email: "wave-two-review@example.test", password: "local-test-password")
    post login_path, params: { email: user.email, password: "local-test-password" }
    user.update!(role: "reviewer")

    get admin_satin_library_path
    assert_response :success
    assert_select 'section[aria-labelledby="satin-etats"] .svg-comparison', count: 7
    assert_select 'section[aria-labelledby="satin-etats"] .svg-comparison[data-variants="2"] img', count: 14
    assert_select "#comparison-trousse", text: "Trousse"
    assert_select "#comparison-chat + .svg-comparison-items img", count: 4
    assert_select "#comparison-gourde ~ .svg-comparison-items strong", text: "Sans gourde"

    get admin_satin_asset_path("chat-raye-fermes", family: "attributs", comparison: "chat")
    assert_response :success
    assert_select "h1", text: "Chat · Poil et yeux"
    assert_select ".svg-comparison-detail figure", count: 4
    assert_select ".svg-comparison-detail img[src=?]", admin_satin_asset_image_path("chat-uni-ouverts")
    assert_select "a[href=?]", admin_satin_library_path(anchor: "comparison-chat"),
      text: /Retour aux visuels 3D/

    get admin_satin_asset_image_path("sac-ferme")
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal Rails.root.join("vendor/meka_illustrations/vague-1/sac.png").binread, response.body
  end

  test "linked assets preserve composite drawings and reuse the approved portraits" do
    user = User.create!(name: "Relecture raccordements", email: "artwork-links@example.test", password: "local-test-password")
    post login_path, params: { email: user.email, password: "local-test-password" }
    user.update!(role: "reviewer")

    action = "e86d7fa5a9d86991b3d3b8faa543ef26f69d999276c0e094ec96b8a078e2bd6e"
    scene = "dc08d6c6a348dae81f564843961974b3fb55ca06c40d70554a3d2b27c96dc050"
    pair = "577acd481c0ca71b060fefd75d64eb3a2531c7fe27beeda944ecf8694290a593"
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => { action => "L’enfant boit", scene => "Quatre animaux", pair => "Portrait d’enfant" }.map do |id, label|
        { "id" => id, "label" => label, "category" => "objets", "tone" => "light", "exercises" => [1] }
      end,
      "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => { "1" => { "code" => "R-CI-T02-E01", "grade" => "CI", "subject" => "READ", "title" => "Action" } }
    }

    with_inventory(catalogue, scene) do
      get admin_svg_asset_path(action)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_satin_asset_image_path("boit")
      assert_select "a[href=?]", admin_svg_asset_image_path(action), text: "Voir le SVG d’origine"

      get admin_satin_asset_path("boit")
      assert_response :success
      assert_select "a[href=?]", admin_svg_asset_path(action), text: "Exercices liés"

      get admin_svg_asset_path(scene)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_svg_asset_image_path(scene)
      assert_select "a[href=?]", admin_satin_asset_path("canard")

      get admin_svg_asset_path(pair)
      assert_response :success
      assert_select ".svg-portrait-pair img[src=?]", admin_satin_asset_image_path("portrait-12")
      assert_select ".svg-portrait-pair img[src=?]", admin_satin_asset_image_path("portrait-11")
      assert_select ".svg-exercise-links a", text: "R-CI-T02-E01"
    end
  end

  test "the satin raccordement links illustrations and preserves the piste as an SVG" do
    password = "local-test-password"
    user = User.create!(name: "Relecture chariot", email: "piste-review@example.test", password:)
    post login_path, params: { email: user.email, password: }
    user.update!(role: "reviewer")

    get admin_satin_library_path
    assert_response :success
    assert_select "#comparison-charge-chariot + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[chariot-vide chariot-charge].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end

    piste = "68adf164705d397e9bb62f9207e56d69efff2bec5db72ca919a156f5a3d4cfbc"
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [{ "id" => piste, "label" => "Essai chargé", "category" => "schemas", "tone" => "light", "exercises" => [1] }],
      "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => { "1" => { "code" => "CT-E01", "grade" => "CE2", "subject" => "CT", "title" => "Essai chargé" } }
    }

    with_inventory(catalogue, piste) do
      get admin_svg_asset_path(piste)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_svg_asset_image_path(piste)
      assert_select ".svg-satin-family a[href=?]", admin_satin_asset_path("chariot-charge")
      assert_select ".svg-exercise-links a", text: "CT-E01"

      get admin_satin_asset_path("chariot-charge")
      assert_response :success
      assert_select "a[href=?]", admin_svg_asset_path(piste), text: "Exercices liés"
    end
  end

  test "the satin collection displays paired scenes and keeps itinerary cues in 2D" do
    password = "local-test-password"
    user = User.create!(name: "Relecture mini-scènes", email: "scene-review@example.test", password:)
    post login_path, params: { email: user.email, password: }
    user.update!(role: "reviewer")

    get admin_satin_library_path
    assert_response :success
    assert_select "#comparison-bateau + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[bateau-flotte bateau-au-fond].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-fenetre + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[fenetre-ouverte fenetre-fermee].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end

    market_route = "c9741a09cf6cf0f6bf771c30782373783d12d23d96168dbd83565dccc37fec5f"
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [{ "id" => market_route, "label" => "La rue du marché", "category" => "objets", "tone" => "light", "exercises" => [1] }],
      "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => { "1" => { "code" => "CM2-CT-ITINERARYD", "grade" => "CM2", "subject" => "CT", "title" => "Choisir un itinéraire" } }
    }

    with_inventory(catalogue, market_route) do
      get admin_svg_asset_path(market_route)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_svg_asset_image_path(market_route)
      assert_select ".svg-satin-family a[href=?]", admin_satin_asset_path("rue-du-marche")
      assert_select ".svg-exercise-links a", text: "CM2-CT-ITINERARYD"

      get admin_satin_asset_path("rue-du-marche")
      assert_response :success
      assert_select "a[href=?]", admin_svg_asset_path(market_route), text: "Exercices liés"
    end
  end

  test "the satin collection pairs exact variants without replacing route illustrations" do
    password = "local-test-password"
    user = User.create!(name: "Relecture variantes", email: "variant-review@example.test", password:)
    post login_path, params: { email: user.email, password: }
    user.update!(role: "reviewer")

    get admin_satin_library_path
    assert_response :success
    assert_select "#comparison-chapeaux + .svg-comparison-items img", count: 4 do |images|
      assert_equal %w[chapeau-vert-sans-ruban chapeau-vert-avec-ruban].map { |id| admin_satin_asset_image_path(id) },
        images.first(2).map { |image| image["src"] }
    end
    assert_select "#comparison-gobelets + .svg-comparison-items img", count: 4 do |images|
      assert_equal %w[gobelet-rouge-petit gobelet-rouge-grand].map { |id| admin_satin_asset_image_path(id) },
        images.first(2).map { |image| image["src"] }
    end

    landmark = "2725d7fb9402748d2bf6ab52016cd10b3912c5258a23dd28298dedf5e222a0dc"
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [{ "id" => landmark, "label" => "Près du banc, Le pot bleu, Le gombo", "category" => "objets", "tone" => "light", "exercises" => [1] }],
      "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => { "1" => { "code" => "CE2-CT-ROUTED", "grade" => "CE2", "subject" => "CT", "title" => "Suivre les repères" } }
    }

    with_inventory(catalogue, landmark) do
      get admin_svg_asset_path(landmark)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_svg_asset_image_path(landmark)
      assert_select ".svg-satin-family a[href=?]", admin_satin_asset_path("pot-bleu")
      assert_select ".svg-exercise-links a", text: "CE2-CT-ROUTED"

      get admin_satin_asset_path("pot-bleu")
      assert_response :success
      assert_select "a[href=?]", admin_svg_asset_path(landmark), text: "Exercices liés"
    end
  end

  test "first-grade reading scenes stay paired and keep directional arrows in their original SVG" do
    password = "local-test-password"
    user = User.create!(name: "Relecture Lecture CI", email: "reading-scene-review@example.test", password:)
    post login_path, params: { email: user.email, password: }
    user.update!(role: "reviewer")

    get admin_satin_library_path
    assert_response :success
    assert_select 'section[aria-labelledby="satin-gestes-lecture-ci"] .svg-card img', count: 36
    assert_select 'section[aria-labelledby="satin-positions-lecture-ci"] .svg-card img', count: 40
    assert_select "#comparison-lecture-ci-leve-pose-cahier + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[leve-cahier pose-cahier].map { |id| admin_satin_asset_image_path(id) }, images.pluck("src")
    end
    assert_select "#comparison-lecture-ci-ballon-seau + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[ballon-devant-seau ballon-derriere-seau].map { |id| admin_satin_asset_image_path(id) }, images.pluck("src")
    end
    assert_select "#comparison-lecture-ci-leve-pose-sac + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[leve-sac pose-sac].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-sur-sous-table + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[cahier-sur-table cahier-sous-table].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-profondeur-mangue-sac + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[mangue-devant-sac mangue-derriere-sac].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-alignement-cahier-seaux + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[cahier-entre-seaux cahier-a-cote-seaux].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-ouvre-ferme-boite + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[ouvre-boite ferme-boite].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-colorie-entoure-ballon + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[colorie-ballon entoure-ballon].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-colorie-entoure-bol + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[colorie-bol entoure-bol].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select 'section[aria-labelledby="satin-vocabulaire-lecture-ci"] .svg-card img[src=?]',
      admin_satin_asset_image_path("visage-portrait-13")
    assert_select 'section[aria-labelledby="satin-vocabulaire-lecture-ci"] .svg-card img[src=?]',
      admin_satin_asset_image_path("soleil-lune-jour-nuit")
    assert_select 'section[aria-labelledby="satin-decors-lecture-ci"] .svg-card img', count: 20
    assert_select 'section[aria-labelledby="satin-suites-lecture-ci"] .svg-card img', count: 8
    assert_select 'section[aria-labelledby="satin-couvertures-lecture-ci"] .svg-card img', count: 12
    assert_select "#comparison-lecture-ci-couverture-sac + .svg-comparison-items img", count: 2 do |images|
      assert_equal %w[livre-sac-cadre-rond livre-sac-cadre-rectangulaire].map { |id| admin_satin_asset_image_path(id) },
        images.map { |image| image["src"] }
    end
    assert_select "#comparison-lecture-ci-ordre-des-objets + .svg-comparison-items img", count: 4 do |images|
      assert_equal %w[suite-ballon-sac-bol suite-bol-ballon-sac suite-bol-sac-ballon suite-sac-ballon-bol].map { |id|
        admin_satin_asset_image_path(id)
      }, images.map { |image| image["src"] }
    end

    lifting = "381266c7c2f631b338ffc86d1dad1fc467bb4f236a8dab7fd08d2a02181fb046"
    position = "1a1dcfb937495d8cf689e44afe69ed93fab979f2ad812bd228553e3a17b35fdc"
    catalogue = {
      "format" => MekaV2::SvgLibrary::FORMAT, "stamp" => MekaV2::SvgLibrary.catalogue_stamp,
      "assets" => [
        { "id" => lifting, "label" => "Lève le sac", "category" => "objets", "tone" => "light", "exercises" => [1] },
        { "id" => position, "label" => "Le cahier sur la table", "category" => "objets", "tone" => "light", "exercises" => [2] }
      ],
      "excluded" => { "standard_ui" => {}, "review_previews" => 0 },
      "exercises" => {
        "1" => { "code" => "R-CI-T03-E01", "grade" => "CI", "subject" => "READ", "title" => "Lève ou pose" },
        "2" => { "code" => "R-CI-L02-E01", "grade" => "CI", "subject" => "READ", "title" => "Sur ou sous" }
      }
    }

    with_inventory(catalogue, lifting) do
      get admin_svg_asset_path(lifting)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_svg_asset_image_path(lifting)
      assert_select ".svg-satin-family a[href=?]", admin_satin_asset_path("leve-sac")
      assert_select ".svg-exercise-links a", text: "R-CI-T03-E01"

      get admin_satin_asset_path("leve-sac")
      assert_response :success
      assert_select "a[href=?]", admin_svg_asset_path(lifting), text: "Exercices liés"

      get admin_svg_asset_path(position)
      assert_response :success
      assert_select ".svg-detail-preview img[src=?]", admin_satin_asset_image_path("cahier-sur-table")
      assert_select ".svg-exercise-links a", text: "R-CI-L02-E01"
    end
  end

  private

  def with_inventory(catalogue, id)
    library = MekaV2::SvgLibrary
    original_root = library::ROOT
    Dir.mktmpdir("meka-svg-test") do |temporary|
      root = Pathname(temporary)
      root.join("index.json").write(catalogue.to_json)
      root.join("assets").mkdir
      root.join("assets/#{id}.svg").write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><path d="M0 0 L8 8"/></svg>')
      root.join("assets/#{'b' * 64}.svg").write(root.join("assets/#{id}.svg").read)
      library.send(:remove_const, :ROOT)
      library.const_set(:ROOT, root)
      yield
    ensure
      library.send(:remove_const, :ROOT)
      library.const_set(:ROOT, original_root)
    end
  end
end
