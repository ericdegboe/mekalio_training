module MekaV2
  # This index contains references and our editorial notes only. A source
  # record or an inventory entry on its own never grants access to a page.
  class ReviewSources
    INVENTORY = "ea69046ba6aa7612daee52c1c4325f2504dec66821b7f87c3cd242282e3d2bb6"
    BENIN_CI = "a967be840646267f853300b5d355868e13287dc5b7e2a4e055d9c4dbee042402"
    NOTIONS = {
      "MATH" => "808d2199ac8bb1ac184dd02ac4462108f918447ec8c766b7186b993e7e3becd3",
      "READ" => "0db6a7d1d0cb609968546c7af11f955cd0afb4ce0c22976bbf8c5df1219b9f2d",
      "CT" => "42716de17104512a66679ce0385d27ae70ccaca5bcc916db5610b7d82ba75086"
    }.freeze
    ROLES = { inspiration: "Inspiration", method: "Méthode", placement: "Positionnement" }.freeze
    TREE_KEYS = %w[method_sources curriculum_sources].freeze

    NOTES_PATH = Rails.root.join("config/review_applications.json")

    class UnavailableIndex
      def pages(unit, lessons:, exercise: nil) = []
      def authorized_document(sha, page) = nil
    end

    def self.index
      # Rails does not reload JSON editorial notes like Ruby source files.
      stamp = NOTES_PATH.mtime if Rails.env.development?
      if !@index || @notes_stamp != stamp
        candidate = new
        # A later request can retry after a file move or archive publication.
        return candidate unless candidate.complete?
        @index = candidate
        @notes_stamp = stamp
      end
      @index
    rescue Sources::Unavailable, SystemCallError, JSON::ParserError, KeyError => e
      Rails.logger.error("Index de relecture indisponible · #{e.message}")
      UnavailableIndex.new
    end

    def complete? = @unavailable.empty?

    def initialize
      docs = checked_json(Sources::ROOT.parent.join("etape_0/inventory.json"), INVENTORY)
      @documents = docs.select do |d|
        %w[LEARNING PEDAGOGY_ONLY].include?(d["role"]) &&
          d.dig("rights", "consultation") == "INTERNAL_REVIEW_ONLY" && d.dig("rights", "source_reuse") == "BLOCKED"
      end.index_by { |d| d.fetch("sha256") }
      @tree, @lessons, @notes, @evidence, @titles, @reading = {}, {}, {}, {}, {}, {}
      @pilot_order = {}
      @unavailable = []
      Sources::NAMES.each do |subject, name|
        load_subject(subject, name)
      rescue Sources::Unavailable, SystemCallError, JSON::ParserError, KeyError => e
        @unavailable << subject
        Rails.logger.error("Relecture PDF indisponible · #{subject} · #{e.message}")
      end
      notes = Sources.json(NOTES_PATH)
      @applications = notes.index_by { |row| row.values_at("unit", "sha256", "page") }
      raise Sources::Unavailable, "Adaptation en double" unless @applications.size == notes.size
    end

    def pages(unit, lessons:, exercise: nil)
      return [] if @unavailable.include?(unit.subject)
      preferred = exercise&.provenance&.fetch("provenance_id", nil)
      refs = lessons.flat_map { |lesson| lesson.provenance.fetch("sources", []) }.flat_map do |group|
        group.fetch("sources").filter_map do |ref|
          next unless included?(@lessons, unit.code, ref)
          type = %w[inspiration design].include?(group["id"]) || ref["usage"] == "inspiration" ? :inspiration : :method
          [type, group["id"] == preferred ? 0 : 1, ref]
        end
      end
      tree_refs = TREE_KEYS.flat_map { |key| unit.metadata.fetch(key, []) }
      evidence = tree_refs.index_by { |ref| pair(ref) }
      TREE_KEYS.each do |key|
        unit.metadata.fetch(key, []).each do |ref|
          next unless included?(@tree, unit.code, ref)
          refs << [key == "method_sources" ? :method : :placement, 2, ref]
        end
      end
      # Use the order of the sealed editorial journal for the two pilot units.
      refs.sort_by.with_index { |(type, priority, ref), i|
        rank = @pilot_order[[unit.code, *pair(ref)]]
        [rank ? -1 : ROLES.keys.index(type), rank || priority, i]
      }
        .uniq { |_, _, ref| pair(ref) }.filter_map do |type, priority, ref|
          row = describe(unit, ref, evidence[pair(ref)], type)
          row&.merge(supplement: priority == 2 && lessons.any?)
        end
    end

    # Intersect each sealed (unit, hash, physical page) with a current
    # reference in an active imported tree or lesson, including on direct GET.
    def authorized_document(sha, page)
      key = [sha, page]
      doc = @documents[sha]
      return unless doc && page.between?(1, doc.fetch("pages"))
      active = CurriculumUnit.joins(:curriculum_tree).where(curriculum_trees: { status: "active", tree_sha256: Sources::TREES.values })
      active = active.where.not(subject: @unavailable)
      ref = { sha256: sha, page: page }
      if (codes = @lessons[key])
        matches = active.where(code: codes).joins(:lessons)
        return doc if matches.where("lessons.provenance @> ?::jsonb", { sources: [{ sources: [ref] }] }.to_json).exists?
      end
      if (codes = @tree[key])
        matches = active.where(code: codes)
        return doc if matches.where("curriculum_units.metadata @> ?::jsonb OR curriculum_units.metadata @> ?::jsonb",
          { method_sources: [ref] }.to_json, { curriculum_sources: [ref] }.to_json).exists?
      end
      nil
    end

    private

    def checked_json(path, sha)
      data = path.binread
      raise Sources::Unavailable, "Référentiel de relecture invalide" unless Digest::SHA256.hexdigest(data) == sha
      JSON.parse(data)
    end

    def pair(ref) = ref.values_at("sha256", "page")
    def included?(index, unit, ref) = index[pair(ref)]&.include?(unit)

    def load_subject(subject, name)
      tree = checked_json(Sources.tree(subject).join("notions_#{name}.json"), NOTIONS.fetch(subject))
      tree.fetch("documents").each { |doc| @titles[[subject, doc.fetch("sha256")]] = doc["label"] }
      tree.fetch("evidence").each { |note| @evidence[[subject, note.fetch("id")]] = note }
      tree.fetch("units").each do |unit|
        TREE_KEYS.each do |field|
          unit.fetch(field, []).each { |ref| (@tree[pair(ref)] ||= Set.new) << unit.fetch("id") }
        end
      end
      Sources.catalogues(subject).each do |folder|
        members = Sources.members(folder)
        members.keys.grep(Sources::UNIT_FILE).each do |path|
          code = File.basename(File.dirname(path))
          Sources.json(folder.join(path)).fetch("provenance").each do |group|
            group.fetch("sources").each { |ref| (@lessons[pair(ref)] ||= Set.new) << code }
          end
        end
        if subject == "READ"
          members.keys.grep(%r{\Abatches/2c_[^/]+/sources\.json\z}).each do |path|
            reading_notes(Sources.json(folder.join(path)))
          end
        else
          names = members.keys.grep(%r{\A(?:compatibility/[^/]+/)?sources[^/]*\.json\z})
          # The correction has priority over its earlier pilot notes.
          names.sort_by { |path| path.include?("correctif") ? 0 : 1 }.each do |path|
            catalogue_notes(subject, path, Sources.json(folder.join(path)))
          end
        end
      end
    end

    def reading_notes(section)
      section.fetch("units").each do |code, refs|
        refs.each { |ref| @reading[[code, *pair(ref)]] = ref }
      end
      pages = section["document_pages"]
      return unless pages.is_a?(Array)

      pages.each { |page| (@notes[["READ", *pair(page)]] ||= []) << page }
    end

    def catalogue_notes(subject, path, section)
      section.fetch("documents").each do |doc|
        doc.fetch("page_notes", []).each do |note|
          key = [subject, doc.fetch("sha256"), note.fetch("page")]
          if path == "sources_correctif_ci_cp2_v2.json"
            note.fetch("links").each do |code, link|
              (@notes[key] ||= []) << link.merge("unit_ids" => [code])
            end
          else
            if note["review_order"]
              Array(note["unit_ids"]).each { |code| @pilot_order[[code, *pair(note)]] = note["review_order"] }
            end
            (@notes[key] ||= []) << note
          end
        end
      end
    end

    def describe(unit, ref, tree_ref, type)
      sha, page = pair(ref)
      doc = @documents[sha]
      return unless doc && page.between?(1, doc["pages"])
      key = [unit.code, sha, page]
      evidence_id = (tree_ref || @reading[key])&.fetch("evidence_id", nil)
      fallback = @evidence[[unit.subject, evidence_id]]
      notes = @notes.fetch([unit.subject, sha, page], [])
      note = notes.find { |n| n["unit_ids"]&.include?(unit.code) } || notes.find { |n| !n.key?("unit_ids") } || {}
      title = @titles[[unit.subject, sha]].presence || doc.fetch("title").tr("_", " ").squish
      short = doc["lineage"][/PAAME2|PNAPAS/] || title.split(/[,·]/).first.strip.truncate(23)
      short = "Bénin" if sha == BENIN_CI
      application = note["application"] || note["meka_application"]
      application = application[unit.code] if application.is_a?(Hash)
      finding = note["finding"] || note["reading_2a1_finding"] || note.dig("findings", unit.code.split("-")[1])
      finding ||= fallback&.fetch("finding", nil)
      revision = @applications[key] if Sources::MATH_MATCHING.include?(unit.code)
      { sha: sha, page: page, quarter_turn: sha == BENIN_CI && [14, 15, 16].include?(page), country: doc.fetch("territory"), title: title, short: short, usage: ROLES.fetch(type),
        role: doc.fetch("role"), lineage: doc.fetch("lineage"), finding: finding,
        application: revision&.fetch("application") || application || @applications.dig(key, "application"),
        application_source: revision&.fetch("source") || (application ? "catalogue" : @applications.dig(key, "source")) }
    end
  end
end
