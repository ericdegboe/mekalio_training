# frozen_string_literal: true

require_relative "proofs"
require_relative "exercise"
require_relative "worksheet"

module Meka
  # Trusted, pre-segmented material only. Never pass request parameters here.
  # Compile across pages first so every dependent revision includes its parents.
  module Document
    module_function

    def compile(batch)
      entries, = Proofs.compiler(batch)
      supports = batch.fetch("supports").to_h { |s| [s.fetch("id"), s] }
      registry, pages = {}, {}
      entries.each do |id, entry|
        parents = entry.fetch("depends_on").to_h { |key| [key, registry.fetch(key).revision] }
        support = entry["support"] && supports.fetch(entry["support"])
        exercise = registry[id] = build(batch, entry, parents, support)
        origin = entry.fetch("origin")
        page = origin["pdf_page"] || origin.fetch("page")
        sheet = pages[page] ||= { document: batch.fetch("document"), page: page, supports: {}, questions: [] }
        sheet[:supports][entry["support"]] = support if support
        sheet[:questions] << { id: id, region: origin["zone"], requires: entry.fetch("depends_on"),
          supports: [entry["support"]].compact, exercise: exercise }.compact
      end
      pages.values.map { |data| Worksheet.new(**data) }.freeze
    end

    def build(batch, entry, parents, support)
      origin, target, visible, private_data = entry.fetch_values("origin","target","public","private")
      alignment = target["alignment"]
      level = alignment&.fetch("unit")&.split("-", 2)&.first
      interaction = { kind: "fields", fields: visible.fetch("fields") }
      interaction[:grid] = support.slice("squares","columns","rows") if support && support["type"] == "grille"
      correction = { printed: private_data.fetch("source"), controls: private_data.fetch("controls"),
                     steps: private_data.fetch("steps"), explanation: private_data["justification"] }
      correction[:answer] = private_data.fetch("answer") if private_data.key?("answer")
      Exercise.new(code: entry.fetch("id"), unit: alignment&.fetch("unit"), grade: level,
        subject: target.fetch("subject"), skill: target.fetch("skill"), role: Exercise::SECTION_ROLES.fetch(origin.fetch("section")),
        prerequisites: alignment&.fetch("prerequisites"), modality: "document",
        source: { kind: "document", document: batch.fetch("document"), sha256: batch.fetch("sha256"),
          family: batch.fetch("lineage_group_id"), origin: origin, alignment: alignment,
          source_grade: target.fetch("source_grade"), support: support, requires: entry.fetch("depends_on"),
          required_revisions: parents, localization: entry.fetch("localization"),
          review: entry.fetch("revision"), internal: true },
        steps: [{ scene: visible.fetch("situation"), prompt: visible.fetch("instruction"), data: visible.fetch("data") }],
        interaction: interaction, correction: correction,
        pedagogy: { guides: private_data.fetch("source_guidance"), errors: private_data.fetch("source_errors"),
                    tools: private_data.fetch("documented_tools"), diagnosis: private_data.fetch("individual_diagnosis") })
    end
    private_class_method :build
  end
end
