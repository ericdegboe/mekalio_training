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
      "catalogue_maths" => "71809afb813cd0e7a6dedda8eeab540e88c2b97bea66e1afc8fad12258d027d3",
      "catalogue_maths_ce2" => "8dfd5a5e6cf307307aca73a082ee4378307fd01ce7595bcc1c3f3c6b04825983",
      "catalogue_maths_cm1" => "d5639528199edaca05fc2b6dc42b05f14d693b760fad1aad44ae36fd57650dd4",
      "catalogue_maths_cm2" => "6091c824ad6e672cfccb134ab77a93c257ad34dff310eabb6821a82ea867d585",
      "catalogue_lecture" => "3acd42b1d0b8995678af7a7c7b5e1414106b7740edd098ac66cd22c65a65b563",
      "catalogue_critique" => "3e7b04b954b3bf0151c4cb96f78925e5b172238b9818c2da35eae80ab0d8a9e2"
    }.freeze
    LEGACY_CI_PINS = {
      "MATH" => "b55ca521f9f8f0f23f4f909ff7e5996796586584cf7d6cda687a141e8fc7c38c",
      "READ" => "546c3f254bd36f734359f110ca6080f146f6168ac7839b196d845f16fe1e7d7c",
      "CT" => MANIFESTS.fetch("catalogue_critique")
    }.freeze
    # Built by extract_meka_renderers.py from the two complementary signed CE2 packs.
    CE2_READER = {
      "apercu.html" => "b29f3bf857affcfb0fb0631fc90a027ac0a83318a1a53450ce9f3f32ca54c3ef",
      "blind_review_ce2.json" => "706932db37abaf59e7249903547bc2fe9c9c9636cb912514421ff67a9193415c"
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
      @members[group] ||= inventory(Rails.root.join("vendor/meka_v2/#{group}.sha256"), MANIFESTS.fetch(group)).freeze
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
      %w[compatibility waves].each do |archive|
        folder.join(archive).glob("**/#{File.basename(name)}").each do |path|
          data = read_match.call(path)
          return data if data
        end
      end
      raise Unavailable, "Fichier scellé introuvable · #{name}"
    end

    def stamp(subject, code)
      MANIFESTS.fetch(catalogue(subject, code.split("-")[1]).basename.to_s)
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
        inventory(folder.join("SHA256SUMS"), pin)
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
