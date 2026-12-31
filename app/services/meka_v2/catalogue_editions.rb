# frozen_string_literal: true

module MekaV2
  # The journal is pinned independently from each package. Its inventory is
  # checked against every old/new unit file, including variants and courses.
  module CatalogueEditions
    PIN = "e26b7514fe9289ded22f82a95a025fc02214634308e5094154857e6091c7e093"
    JOURNAL = Rails.root.join("vendor/meka_v2/editions.json")
    Transition = Data.define(:edition, :code, :group, :stamp, :previous, :version, :archive, :objectives, :sequence) do
      def folder
        subject = Sources::NAMES.key(group.sub(/_c[em][12]\z/, "").delete_prefix("catalogue_"))
        root = Sources.catalogue(subject, code.split("-")[1])
        primary = Sources.units(subject, code.split("-")[1]).join(code)
        root.join(archive, primary.relative_path_from(root))
      end
    end
    module_function

    def index
      return {} unless PIN

      @index ||= begin
        raw = JOURNAL.binread
        raise Sources::Unavailable, "Historique non scellé" unless Digest::SHA256.hexdigest(raw) == PIN
        doc = JSON.parse(raw)
        raise Sources::Unavailable, "Journal invalide" unless doc.fetch("schema") == "meka.catalogue-editions/1"

        stamps = doc.fetch("initial").dup
        result = {}
        doc.fetch("waves").each do |wave|
          label = wave.fetch("edition")
          raise Sources::Unavailable, "Identifiant d’édition" unless label.match?(/\A[a-zA-Z0-9_-]{1,64}\z/)
          wave.fetch("catalogues").each do |group, item|
            before = stamps.fetch(group)
            after = item.fetch("sha256")
            archive = "compatibility/#{label}"
            root = Sources::ROOT.join(group)
            older = Sources.inventory(root.join(archive, "SHA256SUMS"), before)
            newer = Sources.inventory(Rails.root.join("vendor/meka_v2/#{group}.sha256"), Sources::MANIFESTS.fetch(group))
            if after != Sources::MANIFESTS.fetch(group)
              chain = wave_after(doc, group, label)
              newer = Sources.inventory(root.join("compatibility", chain, "SHA256SUMS"), after)
            end
            # No unrelated reference can be silently removed, renamed or changed.
            bundles = ->(tree) { tree.select { |n, _| n.start_with?("units/") }.group_by { |n, _| n.split("/")[-2] } }
            old = bundles.call(older)
            current = bundles.call(newer)
            codes = item.fetch("units")
            unless old.keys.sort == current.keys.sort && codes.any? &&
                old.keys.select { |code| old.fetch(code).sort != current.fetch(code).sort }.sort == codes.sort
              raise Sources::Unavailable, "Unités modifiées hors journal · #{group}"
            end
            codes.each do |code|
              rows = result[code] ||= []
              subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(code.split("-").first)
              raise Sources::Unavailable, "Groupe incompatible" unless Sources.catalogue(subject, code.split("-")[1]) == root
              old.fetch(code).each do |name, hash|
                unless newer["#{archive}/#{name}"] == hash
                  raise Sources::Unavailable, "Archive incomplète · #{name}"
                end
              end
              anchor = Sources::PRE_PILOT.key?(subject) && !Sources::PILOT_UNITS.include?(code) ?
                Sources::PRE_PILOT.fetch(subject) : doc.fetch("initial").fetch(group)
              version = rows.last&.version || Sources.base_version(nil, code)
              rows << Transition.new(label, code, group, after, rows.last&.stamp || anchor,
                version + 1, archive, item.fetch("objectives", {}).fetch(code, {}), item.fetch("order", {}).fetch(code, {}))
            end
            stamps[group] = after
          end
        end
        raise Sources::Unavailable, "Fin d’historique incohérente" unless stamps == Sources::MANIFESTS
        @initial = doc.fetch("initial").freeze
        result.transform_values(&:freeze).freeze
      end
    end

    def wave_after(doc, group, label)
      later = doc.fetch("waves").drop_while { |w| w.fetch("edition") != label }.drop(1)
      later.find { |w| w.fetch("catalogues").key?(group) }.fetch("edition")
    end

    def initial_stamp(group)
      index
      (@initial || Sources::MANIFESTS).fetch(group)
    end

    def for_unit(code)
      index.fetch(code, [])
    end

    # The reference digest is not a digest of its three published retries.
    # Keep both the complete fingerprint and the functional fingerprint. A
    # regenerated template stamp alone does not change a single retry.
    def variant_fingerprints(document)
      models = document["models"] || document.fetch("variants")
      pairs = models.to_h do |row|
        versions = row.fetch("versions")
        raise Sources::Unavailable, "Trois variantes distinctes requises" unless
          versions.size == 3 && versions.pluck("seed").uniq.size == 3
        material = versions.map { |item| item.except("model_sha256") }
        [row.fetch("reference_id"), { full: Meka::Exercise.digest(versions),
          content: Meka::Exercise.digest(material) }.freeze]
      end
      raise Sources::Unavailable, "Référence de variante dupliquée" unless pairs.size == 6 && models.size == 6

      pairs.freeze
    end

    def variants_at(step)
      # Do not read through a database row. Both documents are resolved by
      # the signed journal, even when more than one edition is pending.
      @variants ||= {}
      @variants[[PIN, step]] ||= begin
        subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(step.code.split("-").first)
        successor = for_unit(step.code).find { |event| event.version == step.version + 1 }
        current = successor&.folder || Sources.units(subject, step.code.split("-")[1]).join(step.code)
        prior, actual = [step.folder, current].map { |dir| variant_fingerprints(Sources.json(dir.join("variants.json"))) }
        raise Sources::Unavailable, "Références des variantes incohérentes" unless prior.keys.sort == actual.keys.sort

        prior.to_h do |key, was|
          now = actual.fetch(key)
          [key, { "variants_before" => was[:content], "variants_after" => now[:content],
            "variants_full_before" => was[:full], "variants_full_after" => now[:full],
            "variants_changed" => was[:content] != now[:content] }.freeze]
        end.freeze
      end
    end

    def variants_changed?(step, key)
      variants_at(step).fetch(key).fetch("variants_changed")
    end

    # Existing human receipts predate this journal. Do not replay one on a
    # fresh import if even one intervening edition changed its retry content.
    def original_variants?(unit_code, key, version)
      for_unit(unit_code).none? { |step| step.version <= version && variants_changed?(step, key) }
    end

    def published_order(code, version, templates)
      step = for_unit(code).reverse.find { |event| event.sequence.any? && event.version <= version }
      return unless step

      original, current = step.sequence.values_at("before", "after")
      unless original.uniq.size == original.size && original.sort == current.sort && current == templates.pluck("reference_id")
        raise Sources::Unavailable, "Séquence incohérente · #{code}"
      end
      current
    end

    def objective(code, version)
      row = for_unit(code).reverse.find { |event| event.objectives.any? && event.version <= version }
      row&.objectives&.fetch("after") || for_unit(code).find { |event| event.objectives.any? }&.objectives&.fetch("before")
    end

    # Receipts predating a correction always describe their original edition.
    # A new manifest, on its own, cannot turn an old review into a new one.
    def review_anchor(subject, code)
      first = for_unit(code).first
      base = Sources.units(subject, code.split("-")[1]).join(code)
      [first&.previous || Sources.stamp(subject, code), first&.folder || base]
    end

    def previous_projection(importer, unit, lot, transition)
      importer.project(unit, transition.folder, lot, version: transition.version - 1, stamp: transition.previous)
    end

    # Check both sides of a retained receipt. The in-database ids remain part
    # of the fingerprint. Replacing a template or a channel locally still fails.
    def retained_fingerprint?(exercise, expected)
      unit = exercise.curriculum_unit
      history = for_unit(unit.code)
      return false if history.empty? || exercise.has_changes_to_save?

      lot = exercise.provenance.fetch("lot")
      compiler = Importer.new
      folder = Sources.units(unit.subject, unit.grade_level.code).join(unit.code)
      projected = compiler.project(unit, folder, lot)
      row = projected.exercises.find { |candidate| candidate.fetch(:code) == exercise.code }
      return false unless row && exercise.attributes.slice(*row.keys.map(&:to_s)) == row.deep_stringify_keys

      history.reverse_each do |step|
        old = previous_projection(compiler, unit, lot, step).exercises.find { |r| r.fetch(:code) == exercise.code }
        break unless old && old[:revision] == exercise.revision && !variants_changed?(step, exercise.code)
        attrs = exercise.attributes.merge(old.deep_stringify_keys)
        return true if Meka::Exercise.digest(attrs.slice(*CatalogueReview::CONTENT)) == expected
      end
      false
    end
  end
end
