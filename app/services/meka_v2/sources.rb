module MekaV2
  module Sources
    extend self
    ROOT = Rails.root.parent.join("audit_documentaire_meka/etape_2")
    NAMES = { "MATH" => "maths", "READ" => "lecture", "CT" => "critique" }.freeze
    TREES = {
      "MATH" => "77ddf3ca7ab7385c1d3e45e77d398fe3ba6c3f8fc771917972585288a5abeff4",
      "READ" => "f46e4c64707b1b24301f8e68f9fcfe20ce706bf2c8ff13dd72e8d7b4760e25ac",
      "CT" => "36273f5f175fc3f2d961b725d672e41ece97da0559ac3246831c4b3d1d87d4fd"
    }.freeze
    CT_UNITS = %w[A01 A02 C01 C02 I01 L01 L02 O01 O02 O03].map { |id| "CT-CI-#{id}" }.freeze
    EXPECTED = { "MATH" => 34, "READ" => 42, "CT" => 10 }.freeze
    MATH_MATCHING = %w[M-CI-N01 M-CI-N05 M-CI-P01 M-CI-P05].freeze
    MATH_CALCULATION = (2..7).map { |i| "M-CI-C0#{i}" }.freeze
    MATH_PILOT = "M-CI-C01"
    MATH_RELEASE = "V2-1"
    MATCHING_RELEASE = "V2-2"
    MATH_RELEASES = { MATH_RELEASE => MATH_CALCULATION, MATCHING_RELEASE => MATH_MATCHING }.freeze
    class Unavailable < RuntimeError; end

    GRADES = %w[CI CP2 CE1 CE2 CM1 CM2].freeze
    COUNTS = {
      "MATH" => GRADES.zip([34, 36, 38, 48, 55, 61]).to_h.freeze,
      "READ" => GRADES.zip([42, 36, 29, 28, 30, 31]).to_h.freeze,
      "CT" => GRADES.zip([10, 11, 14, 14, 15, 17]).to_h.freeze
    }.freeze
    MANIFESTS = {
      "catalogue_maths" => "94c276cf3a416a8599afc4afdabd6f275e95f515311b582f3c0ad894331cf76d",
      "catalogue_maths_ce2" => "94cca392af57bb1bbd9ad93232bd796930fbf25720cbfe2e2e6c979eaf1e61e6",
      "catalogue_maths_cm1" => "628017a10c44aa1a2e526b640ac8609f1701a1b209f5f5d16309ba96429d5f62",
      "catalogue_maths_cm2" => "ee32434cc99bf71a8674ffe20262aa4161eb74b0e0fc6147876fed913529039e",
      "catalogue_lecture" => "cc39fe61ee0bb3ade14444d6dd6febe004afb340b1b9f4b2355b4005f9fe7dcf",
      "catalogue_critique" => "1e5ac85eaf3d26d369b9d7701f052c65de9a552bb3e2921b3ee7b17370b54658"
    }.freeze
    MANIFEST_FILES = MANIFESTS.keys.index_with do |group|
      [Rails.root.join("vendor/meka_v2/#{group}.sha256"), ROOT.join(group, "SHA256SUMS")].freeze
    end.freeze
    # A fresh import and an in-place update must expose the same sealed version.
    # A later local edit must always advance beyond the reviewed version.
    PILOT_UNITS = %w[R-CE1-C07 CT-CE2-A02 CT-CE2-I02 CT-CM1-L01].freeze
    PRE_PILOT = {
      "READ" => "3acd42b1d0b8995678af7a7c7b5e1414106b7740edd098ac66cd22c65a65b563",
      "CT" => "3e7b04b954b3bf0151c4cb96f78925e5b172238b9818c2da35eae80ab0d8a9e2"
    }.freeze
    def base_version(lot, code = nil)
      (lot == "CE2-5.2" || code == "M-CE2-M05" || PILOT_UNITS.include?(code)) ? 2 : 1
    end

    def sealed_version(lot, code = nil)
      CatalogueEditions.for_unit(code).last&.version || base_version(lot, code)
    end

    LEGACY_CI_PINS = {
      "MATH" => "b55ca521f9f8f0f23f4f909ff7e5996796586584cf7d6cda687a141e8fc7c38c",
      "READ" => "546c3f254bd36f734359f110ca6080f146f6168ac7839b196d845f16fe1e7d7c",
      "CT" => PRE_PILOT.fetch("CT")
    }.freeze
    # Built by extract_meka_renderers.py from the two complementary signed CE2 packs.
    CE2_READER = {
      "apercu.html" => "580fdfd08f60a3167dab2dc447cae0b3c38de5de5ad3f4f1dd3a4e3f84d00347",
      "blind_review_ce2.json" => "c40e0fda339bff16dc44e74d8eb68b3dc104bfb06122e670607195285777e51e"
    }.freeze

    def ce2_reader(name)
      checked_bytes(Rails.root.join("vendor/meka_v2/ce2"), name, CE2_READER.fetch(name))
    end
    UNIT_FILE = %r{\Aunits/(?:(?<level>ci|cp2|ce1|ce2|cm1|cm2)/)?(?<code>[\w-]+)/pedagogy\.json\z}
    CT_CORRECTED = %w[CT-CI-A01 CT-CI-A02 CT-CI-C01 CT-CI-C02 CT-CI-O01].freeze
    TREE_MANIFESTS = {
      "MATH" => "2596afc24d058ce597736c086d825a594931db5bda0c582bbc591102acf0d68f",
      "READ" => "7d133da650968cb9f9e59888958505f36c573e35174f07638f5d37406f975190",
      "CT" => "cc493e248b7067733431d1d0a6621e0a5a8b1c92c703e633731aee667fcac336"
    }.freeze

    def sha(path) = Digest::SHA256.hexdigest(read(path))
    def json(path) = JSON.parse(read(path))

    def read(path)
      path = Pathname(path)
      group, name = path.relative_path_from(ROOT).to_s.split("/", 2)
      if MANIFESTS.key?(group)
        folder = ROOT.join(group)
        hash = members(folder)[name]
        raise Unavailable, "Fichier absent du manifeste · #{name}" unless hash
        return checked_bytes(folder, name, hash)
      end
      path.binread
    end

    def catalogue(subject, grade = nil)
      suffix = "_#{grade.downcase}" if subject == "MATH" && %w[CE2 CM1 CM2].include?(grade)
      ROOT.join("catalogue_#{NAMES.fetch(subject)}#{suffix}")
    end

    def catalogues(subject)
      GRADES.map { |grade| catalogue(subject, grade) }.uniq
    end

    def tree(subject) = ROOT.join("arbre_#{NAMES.fetch(subject)}")
    def units(subject, grade = "CI") = catalogue(subject, grade).join(subject == "READ" ? "units/#{grade.downcase}" : "units")

    def verify_file(path, expected)
      raise Unavailable, "Empreinte incorrecte · #{path}" unless sha(path) == expected
    end

    def inventory(file, pin)
      raw = file.binread
      raise Unavailable, "Manifeste invalide · #{file}" unless Digest::SHA256.hexdigest(raw) == pin
      raw.lines.to_h do |line|
        hash, name = line.chomp.split("  ", 2)
        [name, hash]
      end
    rescue SystemCallError => e
      raise Unavailable, e.message
    end

    def members(folder)
      group = folder.basename.to_s
      @members ||= {}
      @members[group] ||= begin
        current = inventory(MANIFEST_FILES.fetch(group).first, MANIFESTS.fetch(group))
        subject = NAMES.key(group.delete_prefix("catalogue_"))
        if PRE_PILOT.key?(subject)
          prior = inventory(folder.join("compatibility/pilote_4_initial/SHA256SUMS"), PRE_PILOT.fetch(subject))
          # Old receipts remain valid only for units sealed identically in both editions.
          changed = PILOT_UNITS | CatalogueEditions.index.keys
          retained = ->(path, _) { path.start_with?("units/") && !changed.include?(path.split("/")[-2]) }
          raise Unavailable, "Autre unité modifiée · #{group}" unless prior.select(&retained) == current.select(&retained)
        end
        current.freeze
      end
    end

    def checked_bytes(folder, name, expected)
      # Verify the very bytes consumed, including on an archive fallback.
      # Never accept a namesake or follow links outside the source directory.
      read_match = lambda do |path|
        next unless path.file? && path.realpath.to_s.start_with?(folder.realpath.to_s + "/")
        data = path.binread
        data if Digest::SHA256.hexdigest(data) == expected
      rescue SystemCallError
        nil
      end
      data = read_match.call(folder.join(name))
      return data if data
      # Complete editions retain the relative name under the archive root.
      folder.join("compatibility").glob("*").each do |edition|
        data = read_match.call(edition.join(name))
        return data if data
      end
      %w[compatibility waves].each do |archive|
        folder.join(archive).glob("**/#{File.basename(name)}").each do |path|
          data = read_match.call(path)
          return data if data
        end
      end
      raise Unavailable, "Fichier scellé introuvable · #{name}"
    end

    def stamp(subject, code)
      folder = catalogue(subject, code.split("-")[1])
      updated = CatalogueEditions.for_unit(code).last
      return updated.stamp if updated
      if PRE_PILOT.key?(subject) && !PILOT_UNITS.include?(code)
        members(folder)
        return PRE_PILOT.fetch(subject)
      end
      CatalogueEditions.initial_stamp(folder.basename.to_s)
    end

    def unit_folders(subject, grade: nil)
      dirs = catalogues(subject).flat_map do |folder|
        members(folder).keys.grep(UNIT_FILE).sort.map { |name| folder.join(name).dirname }
      end
      counts = dirs.map { |dir| dir.basename.to_s.split("-")[1] }.tally
      unless counts == COUNTS.fetch(subject) && dirs.all? { |dir| dir.parent == units(subject, dir.basename.to_s.split("-")[1]) }
        raise Unavailable, "Périmètre scellé incorrect · #{subject}"
      end
      grade ? dirs.select { |dir| dir.parent == units(subject, grade) && dir.basename.to_s.split("-")[1] == grade } : dirs
    end

    def verify!(subject, grade: nil)
      CE2_READER.each_key { |name| ce2_reader(name) } if subject == "CT"
      tree_dir = tree(subject)
      inventory(tree_dir.join("SHA256SUMS"), TREE_MANIFESTS.fetch(subject)).each do |path, hash|
        verify_file(tree_dir.join(path), hash)
      end
      verify_file(tree_dir.join("tree_#{NAMES.fetch(subject)}.json"), TREES.fetch(subject))

      folders = grade ? [catalogue(subject, grade)] : catalogues(subject)
      folders.each do |folder|
        pin = MANIFESTS.fetch(folder.basename.to_s)
        inventory(MANIFEST_FILES.fetch(folder.basename.to_s).last, pin)
        members(folder)
        dependency = subject == "READ" ? "shared/dependencies.json" : "dependencies.json"
        next unless members(folder).key?(dependency)

        json(folder.join(dependency)).fetch("files").each do |file|
          next unless file["path"].start_with?("meka_admin/")
          verify_file(Rails.root.parent.join(file["path"]), file["sha256"])
        end
      end
      unit_folders(subject, grade: grade).each do |dir|
        %w[pedagogy autonomy templates review variants v2_batch].each do |file|
          read(dir.join("#{file}.json"))
        end
      end
      true
    end
  end
end
