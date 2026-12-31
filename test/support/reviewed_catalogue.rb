# frozen_string_literal: true

# Run legacy proof and release checks against the exact manifests those proofs
# signed. Reuse the production byte verifier. No simulated resolver or receipt.
module ReviewedCatalogue
  def with_reviewed_catalogue
    editions = MekaV2::CatalogueEditions
    return yield unless editions::PIN

    sources = MekaV2::Sources
    editions.index
    raw = editions::JOURNAL.binread
    assert_equal editions::PIN, Digest::SHA256.hexdigest(raw)
    journal = JSON.parse(raw)
    pins = journal.fetch("initial")
    files = sources::MANIFEST_FILES.dup
    pins.each do |group, pin|
      next if pin == sources::MANIFESTS.fetch(group)
      event = journal.fetch("waves").find { |row| row.fetch("catalogues").key?(group) }
      manifest = sources::ROOT.join(group, "compatibility", event.fetch("edition"), "SHA256SUMS")
      assert_equal pin, Digest::SHA256.file(manifest).hexdigest
      files[group] = [manifest, manifest]
    end
    cache = sources.instance_variable_get(:@members)
    begin
      sources.instance_variable_set(:@members, {})
      stub_const(sources, :MANIFESTS, pins.freeze) do
        stub_const(sources, :MANIFEST_FILES, files.freeze) do
          stub_const(editions, :PIN, nil) { yield }
        end
      end
    ensure
      sources.instance_variable_set(:@members, cache)
    end
  end
end
