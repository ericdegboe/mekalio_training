# frozen_string_literal: true

module Meka
  # Read the same versioned files as PrimaryCurriculumImporter.
  # No dependence on a seed, mission assignment or a database import.
  class Catalogue
    class Unavailable < StandardError; end

    def self.nodes
      @nodes ||= begin
        graph = JSON.parse(Ci::KnowledgeGraph::FILE.read)
        raise Unavailable unless graph.fetch("schema") == 1
        graph.fetch("unites").freeze
      end
    rescue KeyError, JSON::ParserError, SystemCallError => e
      raise Unavailable, "Graphe indisponible (#{e.class})"
    end

    # Offline inventory only. Reserved roles never enter the pupil selector.
    def self.each
      return enum_for(:each) unless block_given?
      CiAdapter.each { |exercise| yield exercise }
      nodes.each_value do |node|
        next if node.fetch("classe") == "CI"
        cards(node).each { |card| yield PrimaryAdapter.new(node, card).exercise }
      end
    end

    def self.practice(unit)
      node = nodes.fetch(unit) { raise ActiveRecord::RecordNotFound }
      raise ActiveRecord::RecordNotFound if node["classe"] == "CI"
      bank = cards(node).select { |card| PrimaryAdapter.role!(node, card) == "PRAC" }
      raise Unavailable if bank.empty?
      [node, bank]
    end

    def self.cards(node)
      grade, subject, unit = node.values_at("classe", "matiere", "id")
      prefix = { "MATH" => "M", "READ" => "L", "CT" => "PC" }.fetch(subject)
      raise Unavailable unless Exercise::GRADES.drop(1).include?(grade) &&
        unit.match?(/\A#{grade}-#{prefix}\d{2}\z/)
      folder = "programme/primaire/#{grade}/#{subject}/#{unit.split("-").last}"
      raise Unavailable unless folder == node.fetch("dossier")

      raw = Ci::KnowledgeGraph::ROOT.join(folder, "unite.json").read
      raise Unavailable unless Digest::SHA256.hexdigest(raw) == node.fetch("empreintes").fetch("unite.json")
      data = JSON.parse(raw)
      raise Unavailable unless %w[id title prerequis methode invariant].all? { |key| data.fetch(key) == node.fetch(key) }
      cards = data.fetch("exercices")
      raise Unavailable unless cards.is_a?(Array) && cards.pluck("code").uniq.size == cards.size &&
        cards.map { |card| PrimaryAdapter.role!(node, card) }.tally == node.fetch("effectifs")
      cards
    rescue KeyError, ArgumentError, JSON::ParserError, SystemCallError => e
      raise Unavailable, "Unité indisponible (#{e.class})"
    end
    private_class_method :cards
  end
end
