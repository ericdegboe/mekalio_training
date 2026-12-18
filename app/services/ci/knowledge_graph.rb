# Project the common catalogue onto one CI skill at a time.
class Ci::KnowledgeGraph
  ROOT = Pathname.new(ENV.fetch("MEKA01_ROOT", Rails.root.join("../meka_01").to_s))
  FILE = ROOT.join("programme/primaire/graphe.json")

  def self.nodes
    @nodes ||= begin
      data = JSON.parse(FILE.read)
      raise "Unknown curriculum" unless data.fetch("schema") == 1
      data.fetch("unites").select { |id, _| id.start_with?("CI-") }.freeze
    end
  end

  def self.node(code)
    nodes.fetch("CI-#{code}")
  end

  def self.links(code)
    entry = node(code)
    edges = entry.fetch("prerequis").map { |id| [id, "prerequis", nodes.fetch(id)["invariant"]] }
    %w[passerelles rappels].each do |key|
      entry.fetch(key, []).each do |edge|
        edges << [edge["id"], key, edge["usage"]] if nodes.key?(edge["id"])
      end
    end
    edges
  end

  def self.for(task)
    n = node(task.dig(:unit, :code))
    { node: n.fetch("id"), prerequisites: n.fetch("prerequis"), skill: task.dig(:skill, :code),
      method: task.dig(:skill, :method), invariant: task.dig(:item, :principle) || task.dig(:skill, :principle),
      principle: n.fetch("invariant"), variant: task.dig(:item, :code) }
  end

  def self.evidence(attempt)
    codes = links(attempt.unit).map { |id,| id.delete_prefix("CI-") }
    rows = attempt.child.attempts.where(campaign: attempt.campaign, unit: codes)
      .where("id < ?", attempt.id).where.not(outcome: "retry").order(id: :desc)
      .pluck(:unit, :id, :outcome, :number).uniq(&:first)
    rows.to_h { |code, id, outcome, n| [code, { source: id, status: outcome, autonomous: outcome == "correct" && n == 1 }] }
  end
end
