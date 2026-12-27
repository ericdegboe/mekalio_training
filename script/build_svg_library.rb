require "tmpdir"

# Run via bin/rails runner script/build_svg_library.rb. All data access is
# read-only. A complete browser inventory is published with an atomic rename.
abort "Base locale MEKA requise" unless Rails.env.local? &&
  ApplicationRecord.connection.current_database == "meka_v2_#{Rails.env}"

library = MekaV2::SvgLibrary
FileUtils.mkdir_p(library::ROOT.join("assets"), mode: 0o700)
Dir.mktmpdir("build-", library::ROOT) do |build|
  directory = Pathname(build)
  plan = { "readers" => {}, "review_previews" => {}, "pages" => [], "exercises" => {} }
  renderers = Rails.root.join("app/javascript/meka_renderers")
  imports = renderers.glob("**/*.js").to_h do |file|
    relative = file.relative_path_from(renderers).to_s
    ["meka_renderers/#{relative.delete_suffix('.js')}", "/modules/#{relative}"]
  end
  atlases = {}
  cm1_cards = {}
  stamp = nil
  ApplicationRecord.transaction(isolation: :repeatable_read) do
    ApplicationRecord.connection.execute("SET TRANSACTION READ ONLY")
    stamp = library.catalogue_stamp
    VariableBank.where(subject: "READ", kind: "visual_atlas", active: true).pluck(:code, :entries).each do |code, data|
      atlases[code] = data.slice("drawing", "atlas") if data.dig("atlas", "glyphs")
    end
    atlas_tags = atlases.map do |code, atlas|
      %(<script type="application/json" id="meka-atlas-#{ERB::Util.html_escape(code)}">#{ERB::Util.json_escape(atlas.to_json)}</script>)
    end.join
    pending = []
    renderer = Admin::CatalogueController.renderer
    write_page = lambda do
      return if pending.empty?

      name = "page-#{plan['pages'].length}.html"
      directory.join(name).write(<<~HTML)
        <!doctype html><html lang="fr" data-theme="light"><meta charset="utf-8">
        <link rel="stylesheet" href="/css/mekalio.css"><link rel="stylesheet" href="/css/meka_v2.css">
        <link rel="stylesheet" href="/css/review_comparison.css">
        <script type="importmap">#{imports.to_json.then { |json| %({"imports":#{json}}) }}</script>
        <body class="admin-space">#{atlas_tags}
        #{pending.join}
        <script type="module">
          import { mountMaterial } from "meka_renderers/material";
          window.materialsReady = Promise.all([...document.querySelectorAll('[data-controller="exercise-material"]')]
            .map(item => mountMaterial(item)));
          window.materialsReady.catch(error => { window.materialError = error.message });
        </script>
      HTML
      plan["pages"] << name
      pending.clear
    end

    library.exercises.preload(:lesson, curriculum_unit: :grade_level).find_each do |exercise|
      unit = exercise.curriculum_unit
      id = exercise.id
      title = exercise.payload.dig("source", "support", "title").presence || unit.title
      plan["exercises"][id.to_s] = { "code" => exercise.code, "grade" => unit.grade_level.code,
        "subject" => unit.subject, "title" => title }
      drawing = if unit.strict_hold?
        MekaV2::SealedReader.reading_unit_cards(unit).fetch("hold")
      else
        MekaV2::SealedReader.reading_svg(exercise)
      end
      if drawing
        # Keep the signed full-page preview on the exercise, outside the gallery.
        digest = MekaV2::Sources.sha(drawing)
        (plan["review_previews"][digest] ||= []) << id
      elsif (route = MekaV2::SealedReader.exercise_route(exercise))
        folder = MekaV2::Sources.catalogue(unit.subject, unit.grade_level.code)
        name = "#{folder.basename}.html"
        cm1_math = unit.subject == "MATH" && unit.grade_level.code == "CM1"
        unless plan["readers"].key?(name)
          document = MekaV2::SealedReader.document(unit)
          directory.join(name).write(document)
          if cm1_math
            data = JSON.parse(document.match(/<script id="catalogue" type="application\/json">(.*?)<\/script>/m)[1])
            # The CM1 DOM exposes the card identifier, distinct from the reference code.
            cm1_cards = data.fetch("units").flat_map { |row| row.fetch("cases") }
              .to_h { |item| [item.fetch("id"), item.fetch("cards").first.fetch("id")] }
          end
        end
        (plan["readers"][name] ||= []) << { "route" => route, "id" => id,
          "displayCode" => (cm1_cards.fetch(exercise.code) if cm1_math) }.compact
      else
        html = renderer.render(partial: "admin/catalogue/pupil_task", locals: { exercise: exercise, satin: false })
        pending << %(<article style="width:510px" data-exercise-id="#{id}">#{html}</article>)
        write_page.call if pending.size >= 20
      end
    end
    write_page.call
  end
  abort "Aucun exercice importé" if plan["exercises"].empty?

  directory.join("plan.json").write(plan.to_json)
  puts "#{plan['exercises'].size} exercices à analyser"
  success = system("node", Rails.root.join("script/build_svg_library.cjs").to_s, directory.to_s)
  abort "Inventaire SVG non publié" unless success && stamp == library.catalogue_stamp

  data = JSON.parse(directory.join("result.json").read)
  assets = data.fetch("assets")
  abort "Couverture incomplète" unless data.delete("processed").sort == plan["exercises"].keys.map(&:to_i).sort
  abort "Visuels invalides" unless assets.all? do |asset|
    asset.fetch("id").match?(library::ID) && library::CATEGORIES.key?(asset.fetch("category")) &&
      %w[light dark].include?(asset.fetch("tone")) && asset.fetch("exercises").any? &&
      asset.fetch("exercises").all? { |id| plan["exercises"].key?(id.to_s) }
  end
  assets.each do |asset|
    file = "#{asset.fetch('id')}.svg"
    File.rename(directory.join("assets", file), library::ROOT.join("assets", file))
  end
  data.merge!("format" => library::FORMAT, "stamp" => stamp, "exercises" => plan["exercises"])
  index = directory.join("index.json")
  index.write(data.to_json)
  File.rename(index, library::ROOT.join("index.json"))
  puts "#{assets.size} visuels uniques · #{data.fetch('illustrated_exercises')} exercices avec SVG"
end
