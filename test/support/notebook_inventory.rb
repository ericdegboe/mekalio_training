# frozen_string_literal: true

# Independent oracle used only by tests. No teacher key, approved flag or
# content from this design inventory is passed into a production page.
module NotebookInventory
  ROOT = Rails.root.join("../docs/cartographie_cahier_v2_2").freeze

  def inventory(subject, displays)
    ROOT.join("CARTOGRAPHIE.jsonl").each_line.filter_map do |line|
      next unless line.include?(%Q("#{subject}"))

      row = JSON.parse(line)
      next unless row["subject"] == subject

      display = row.dig("views", 0, "display")
      row if displays.include?("#{display.fetch('component')}.#{display.fetch('mode')}")
    end
  end

  def direct_editions
    @direct_editions ||= inventory("READ", %w[direct.decoding])
  end

  def text_editions
    @text_editions ||= inventory("READ", %w[document.text direct.letter direct.print])
  end

  def document_editions
    @document_editions ||= inventory("READ", %w[document.phrasing document.words document.links document.evidence
      document.index document.speech document.letter document.steps])
  end

  def illustrated_editions
    @illustrated_editions ||= inventory("READ", %w[table.data map.plan map.diagram picture.model
      picture.print picture.bowls picture.comic])
  end
end
