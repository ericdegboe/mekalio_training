# bin/rails runner script/check_primary_rendering.rb
# Contrôle en lecture seule des supports dans le moteur de rendu de l’admin.
raise unless Rails.env.development? || Rails.env.test?
ApplicationRecord.while_preventing_writes do
  batch = ImportBatch.where(source: PrimaryCurriculumImporter::SOURCE, status: "completed").order(id: :desc).first!
  controller = Admin::NotionsController.new
  controller.set_request!(ActionDispatch::Request.new(Rack::MockRequest.env_for("/admin/catalogue")))
  controller.set_response!(ActionDispatch::Response.new)
  view = controller.view_context
  failures = []
  totals = Hash.new(0)
  batch.sync_report.fetch("ids").each do |code, (nid, vid, mid, count)|
    next if mid.nil?
    unit = CurriculumUnitVersion.find_by!(id: vid, notion_id: nid)
    cards = Exercise.where(notion_id: nid).index_by(&:code)
    raise code unless cards.length == count
    CiCurriculumImporter::FILES.each_key do |section|
      doc = unit.public_send(section)
      expected = cards.select { |_, e| section == :assessment ? e.bilan? : section == :exercises && e.training_card? }
      html = view.curriculum_document(doc, bilan_cards: section == :assessment ? expected : {}, math_notation: code.include?("-M"))
      body = Nokogiri::HTML5.fragment(html)
      ids = body.css("a[aria-label]").map { |a| a["aria-label"].delete_prefix("Voir la fiche ") }
      raise code if body.text.strip.blank? || body.at_css("script, iframe")
      absent = expected.keys - body.text.scan(/(?:CP2|CE1|CE2|CM1|CM2)-(?:MATH|READ|CT)-\d{2}-(?:PRAC|IND|RET|ASMT-[AB])-\d{2}/)
      failures << [code, section, "texte", absent.first(2)] if absent.any?
      if section == :assessment && ids.sort != expected.keys.sort
        failures << [code, "liens", (expected.keys - ids).first(2)]
      end
      totals[:documents] += 1
      totals[:liens] += ids.size
      totals[:references] += expected.length
    end
  end
  puts({ lot: batch.id, resultats: totals, ecarts: failures.length, exemples: failures.first(5) }.to_json)
  raise "Écarts à corriger" if failures.any?
end
