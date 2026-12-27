require "test_helper"
require_relative "../support/meka_v2_review_scope"
require_relative "../support/ci_review_fixture"
require "open3"

class MekaV2ReviewTest < ActionDispatch::IntegrationTest
  include MekaV2ReviewScope
  include CiReviewFixture
  MATH_UNIT, EXERCISE, FIRST_PAGE = if MATCHING
    ["M-CI-N01", "M-CI-N01-DUOS", 18]
  elsif CALCULATION
    ["M-CI-C02", "M-CI-C02-VOIR1", 38]
  else
    ["M-CI-C01", "M-CI-C01-PLUS1", 31]
  end
  PAAME = "1ac9a379129e15a6b0774b6e74abc65a41e840cf695700c1f79424c653f73616"
  PNAPAS = "e4fc975e5d26b8c30c4eb0e9dc616f8c4deda3e5e53a232be9a38639a4d7c248"
  ALLOPROF = "6c3a654f9a3a39f6960cf8d889fb1d310e1a4ce87bad67ae0c26792a95924859"

  setup do
    @user = User.create!(name: "Relecture", email: "relecture@example.test", password: "local-test-password")
  end

  test "CI files are resolved by digest despite unrelated root changes and moved originals" do
    %w[compatibility waves].each do |archive|
      with_ci_archive do |folder, name, pin|
        target = folder.join(archive, "release", name)
        target.dirname.mkpath
        target.write("unverified")
        assert_raises(MekaV2::Sources::Unavailable) { MekaV2::Sources.checked_bytes(folder, name, pin) }
        target.write("CI")
        assert_equal "CI", MekaV2::Sources.checked_bytes(folder, name, pin)
      end
    end
    MekaV2::Sources::EXPECTED.each do |subject, total|
      assert_equal total, MekaV2::Sources.unit_folders(subject, grade: "CI").size
    end
  end

  test "an unavailable signed index denies PDF access and leaves exercises readable" do
    partial = Class.new(MekaV2::ReviewSources) do
      def load_subject(subject, name)
        raise MekaV2::Sources::Unavailable if subject == "MATH"
        super
      end
    end
    missing = Class.new(MekaV2::ReviewSources) do
      def initialize
        raise MekaV2::Sources::Unavailable
      end
    end
    import("MATH", MATH_UNIT)
    unit = CurriculumUnit.find_by!(code: MATH_UNIT)
    [partial, missing].each do |source|
      index = source.index
      assert_empty index.pages(unit, lessons: unit.lessons)
      assert_nil index.authorized_document(PAAME, FIRST_PAGE)
      refute_same index, source.index
    end
  end

  test "only a signed and imported physical page can be previewed by an active reviewer" do
    url = admin_source_page_path(PAAME, FIRST_PAGE)
    get url
    assert_response :forbidden
    sign_in
    get url
    assert_response :not_found
    import("MATH", MATH_UNIT)
    get admin_source_page_path("f" * 64, 31)
    assert_response :not_found
    get admin_source_page_path(PAAME, 157)
    assert_response :not_found
    get admin_source_page_path(PAAME, 999)
    assert_response :not_found
    get "/admin/sources/#{PAAME}/page/0"
    assert_response :not_found
    get "/admin/sources/#{PAAME}/page/#{FIRST_PAGE}.png"
    assert_response :not_found
    get url
    assert_png
    @user.update!(role: "reviewer")
    pages = MATCHING ? [[MekaV2::ReviewSources::BENIN_CI, 14], [PNAPAS, 34], [PNAPAS, 38]] :
      [[PAAME, 43], [PNAPAS, 40], [ALLOPROF, 3]]
    pages.each do |sha, page|
      get admin_source_page_path(sha, page)
      assert_png
    end
    @user.update!(active: false)
    get url
    assert_response :forbidden
  end

  test "wrong digests, paths and a forged database reference do not authorize a page" do
    import("MATH", MATH_UNIT)
    source = MekaV2::ReviewSources.index
    doc = source.authorized_document(PAAME, FIRST_PAGE)
    assert doc
    preview = MekaV2::SourcePreview
    assert_nil preview.send(:verified_bytes, doc.merge("sha256" => "0" * 64))
    assert_nil preview.send(:verified_bytes, doc.merge("paths" => ["../outside.pdf"]))
    extra = MATCHING ? source.authorized_document(PNAPAS, 34) : source.authorized_document(ALLOPROF, 3)
    assert_nil preview.send(:verified_bytes, extra.merge("sha256" => PAAME))
    assert_equal 4, preview::EXCEPTIONS.size
    unit = CurriculumUnit.find_by!(code: MATH_UNIT)
    unit.update!(metadata: unit.metadata.merge("method_sources" => [{ "sha256" => PAAME, "page" => 157 }]))
    assert_nil source.authorized_document(PAAME, 157)
    assert_not source.pages(unit, lessons: unit.lessons).any? { |page| page[:page] == 157 }
  end

  test "the pupil task precedes the private answer, with primary pages first on unit and exercise" do
    import("MATH", MATH_UNIT)
    sign_in
    ex = show(EXERCISE)
    assert_select ".resolved-task h2", "Ce que voit l’élève"
    assert_select ".resolved-task + .private-answer", /Corrigé privé/
    assert_select ".resolved-task", text: /math_declarative|sondes|Paire ·|MATH-UNITS-AREA|Corrigé privé/, count: 0
    assert_select ".exercise-speech details:not([open])"
    assert_select "details.technical-section:not([open]) .linked-banks", /MATH-UNITS-AREA/
    assert_select ".technical-section .record-tags", /math_declarative/
    assert_select "#edition:not([open])"
    2.times do |i|
      get admin_record_path("units", ex.curriculum_unit) if i == 1
      assert_response :success
      assert_includes response.headers["Cache-Control"], "no-store"
      assert_select "meta[name='turbo-cache-control'][content='no-cache']"
      assert_select ".review-grid > .review-content + .source-panel .legal-banner[data-policy=INTERNAL_REVIEW_ONLY]", /source_reuse: BLOCKED/
      pages = CALCULATION ? [38, 39, 43] : [31, 43]
      tabs = pages.map { |n| "Inspiration · PAAME2 p. #{n}" } + [40, 60].map { |n| "Méthode · PNAPAS p. #{n}" }
      tabs = ["Inspiration · Bénin p. 14", "Inspiration · PAAME2 p. 18",
        "Méthode · PNAPAS p. 34", "Méthode · PNAPAS p. 38"] if MATCHING
      assert_equal tabs, css_select(".source-panel > .src-tabs > button").map { |b| b.text.squish }
      assert_select ".src-tab[aria-pressed=true]", count: 1
      assert_select ".review-jump[data-turbo=false]", count: 2
      assert_select ".pdf-frame img", count: 1
      if MATCHING
        assert_select ".pdf-frame img[src=?]", admin_source_page_path(MekaV2::ReviewSources::BENIN_CI, 14)
        assert_select ".source-body section:not([hidden]) .src-meta", /Bénin.*BJ-CURRICULA-REVISES.*14/m
        assert_select ".source-body section:not([hidden]) .src-note", /Adaptation MEKA.*distribution des cuillères/m
        assert_select ".source-body .pdf-frame > span", /Agrandir la page 14/
      else
        assert_select ".pdf-frame img[src=?]", admin_source_page_path(PAAME, FIRST_PAGE)
        assert_select ".source-body section:not([hidden]) .src-meta", /Sénégal.*SN-PAAME2-2024.*LEARNING.*#{FIRST_PAGE}/m
        if CALCULATION
          assert_select ".source-body section:not([hidden]) .src-note", /éléments partis.*Adaptation MEKA/m
        else
          assert_select ".source-body section:not([hidden]) .src-note", /Un apport à un groupe.*Adaptation MEKA/m
          assert_select ".source-body section:not([hidden]) .src-note small", /maquette validée/
        end
        assert_select ".source-body .pdf-frame > span", /Agrandir la page #{FIRST_PAGE}/
      end
      assert_select ".source-body .pdf-frame + .src-error + .src-meta + .src-note", count: css_select(".source-body section").size
      refute_includes response.body, "Documents externe/"
      refute_includes response.body, "data:image/png"
    end
  end

  test "READ, CT and tree-only units get evidence, including grade-specific editorial notes" do
    import("READ", "R-CI-D04")
    import("CT", "CT-CI-C01", "CT-CI-L01")
    sign_in
    show("R-CI-D04-E01")
    assert_select ".src-meta", /Sénégal/
    assert_select ".src-note", /Constat/
    assert_select ".src-note", /Adaptation MEKA Non renseignée pour cette page/
    %w[CT-CI-C01 CT-CI-L01].each do |code|
      show(CurriculumUnit.find_by!(code: code).exercises.first.code)
      assert_select ".source-body section:not([hidden]) .src-note", /Adaptation MEKA/
      assert_select ".source-body section:not([hidden]) .src-note", text: /Non renseignée/, count: 0
    end
    uncovered = CurriculumUnit.find_by!(code: "R-CI-D01")
    assert_empty uncovered.lessons
    get admin_record_path("units", uncovered)
    assert_select ".source-body .src-meta", /Page physique PDF/
    assert_select ".pdf-frame img", count: 1
    assert_select ".src-note", /Constat/
  end

  test "spoken clues include all per-field instructions before the choices" do
    import("READ", "R-CI-D07", "R-CI-D12", "R-CI-D13")
    sign_in
    total = 0
    Exercise.order(:code).each do |ex|
      show(ex.code)
      instructions = ex.payload.dig("steps", 0, "data", "parameters").select { |p| p["id"].start_with?("instruction_script") }
      assert_equal instructions.pluck("value").sort, css_select(".spoken-content li span").map(&:text).sort
      assert_select ".spoken-content ~ .task-field"
      assert_select ".exercise-speech details[open]", count: 0
      total += 1
    end
    assert_equal 18, total
    show("R-CI-D07-E01")
    assert_select ".spoken-content", /Je passe dans une aiguille pour coudre/
    show("R-CI-D12-E06")
    assert_select ".spoken-content li", count: 3
  end

  test "root sound ledger fills fourteen cues and reimport leaves edited variants alone" do
    import("READ", "R-CI-D04", "R-CI-D05")
    sign_in
    before = Exercise.all.index_by(&:code).transform_values(&:attributes)
    assert_equal 12, before.size
    total = 0
    Exercise.find_each do |ex|
      show(ex.code)
      sounds = ex.speech_specs.select { |cue| cue.key?("stimulus_id") }
      total += sounds.size
      assert_select ".spoken-content .phonetics", count: sounds.size
      assert_select ".spoken-content .articulation", count: sounds.size
      sounds.each do |cue|
        assert_equal [false, false], cue.values_at("media_available", "transcript_visible")
        assert_includes css_select(".spoken-content").sole.text, cue.dig("stimulus_spec", "articulation_fr")
        assert_includes css_select(".spoken-content").sole.text, cue.dig("stimulus_spec", "ipa")
      end
      refute_includes css_select(".resolved-task").sole.text, "Référence sonore seule"
      ex.update!(speech_specs: ex.speech_specs.map { |s| s.except("stimulus_spec") })
    end
    assert_equal 14, total
    import("READ", "R-CI-D04", "R-CI-D05")
    Exercise.find_each { |ex| assert_equal before.fetch(ex.code).except("updated_at"), ex.attributes.except("updated_at") }
    ex = Exercise.find_by!(code: "R-CI-D05-E01")
    MekaV2::Editor.apply!(ex, { "reference_seed" => ex.template_defaults.fetch("analogue_seed") })
    assert ex.reload.speech_specs.first.dig("stimulus_spec", "ipa")
    saved = ex.attributes
    import("READ", "R-CI-D05")
    assert_equal saved, ex.reload.attributes
  end

  test "framing, elision, underlining, splitting and font weights follow the public tokens" do
    import("READ", *%w[D03 D04 D08 D12 F03 T01 T04].map { |name| "R-CI-#{name}" })
    sign_in
    { "F03-E01" => "ma", "T01-E02" => "pour", "D03-E05" => "bol", "D08-E03" => "histoire", "D08-E04" => "L’" }.each do |ref, word|
      show("R-CI-#{ref}")
      assert_select ".reading-support .framed-word", text: word, count: 1
    end
    show("R-CI-F03-E06")
    assert_select ".framed-word", "nos"
    assert_select ".underlined-word", "vos"
    show("R-CI-D04-E06")
    assert_equal %w[o u é i], css_select(".reading-support .underlined-letter").map(&:text)
    assert_equal %w[o u é i], css_select(".choice-list .underlined-letter").map(&:text)
    show("R-CI-D12-E02")
    assert_select ".reading-support .split-mark", count: 4
    assert_select ".choice-list .split-mark", count: 4
    show("R-CI-T04-E04")
    assert_select ".reading-support .weight-bold", "cinq"
    assert_select ".reading-support .weight-regular", count: 3
    show("R-CI-T04-E02")
    assert_select ".choice-list .weight-bold", count: 2
    assert_select ".choice-list .weight-regular", count: 2
  end

  test "the public D02 and T02 SVG traces retain every path in its row and card" do
    import("READ", "R-CI-D02", "R-CI-T02")
    sign_in
    materials = []
    Exercise.order(:code).each do |ex|
      show(ex.code)
      assert_select ".resolved-task", text: /Lettre tracée|□/, count: 0
      fields = ex.payload.dig("interaction", "fields")
      assert_select ".ink-choices li", count: fields.size * 4
      params = ApplicationController.helpers.reading_parameters(ex)
      expected = fields.each_with_index.flat_map do |field, i|
        (1..4).map { |n| params.fetch(params["baseline"] ? "ink_#{field['id']}_#{n}" : "path_#{i + 1}_#{n}") }
      end
      choices = css_select(".ink-choices script").flat_map { |s| JSON.parse(s.text).fetch("paths") }
      assert_equal expected, choices
      assert_select ".ink-samples li", count: params["baseline"] ? fields.size : 0
      css_select(".reading-paths script").each { |s| materials << JSON.parse(s.text) }
    end
    out, error, status = Open3.capture3("node", Rails.root.join("script/v2_render_materials.mjs").to_s,
      stdin_data: { materials: materials, atlases: {} }.to_json)
    assert status.success?, error
    draws = JSON.parse(out)
    assert_equal 63, draws.sum { |x| x["tiles"].size }
    materials.zip(draws).each do |data, result|
      result["tiles"].each_with_index do |svg, i|
        root = Nokogiri::XML(svg, &:strict).root
        assert_equal data.dig("style", "view_box"), root["viewBox"]
        assert_equal data["paths"][i], root.at_css("path")["d"]
        assert_equal data.dig("style", "baseline") ? 2 : 0, root.css("line").size
        assert_empty root.css("image, script, foreignObject")
      end
    end
  end

  private

  def import(subject, *codes)
    codes.each { |code| MekaV2::Importer.new(subject: subject, grade: code.split("-")[1], lot: code).run! }
  end

  def sign_in
    post login_path, params: { email: @user.email, password: "local-test-password" }
    assert_redirected_to admin_root_path
  end

  def show(code)
    ex = Exercise.find_by!(code: code)
    get admin_record_path("exercises", ex)
    assert_response :success
    ex
  end

  def assert_png
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_includes response.headers["Cache-Control"], "private"
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_equal "same-origin", response.headers["Cross-Origin-Resource-Policy"]
    assert response.body.b.start_with?(MekaV2::SourcePreview::PNG)
    assert_equal 1200, response.body.b.byteslice(16, 8).unpack("NN").max
  end
end
