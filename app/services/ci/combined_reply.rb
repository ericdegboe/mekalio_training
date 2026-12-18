# frozen_string_literal: true

# Ask Ollama to constrain a single generated message to an approved tool and a
# sentence. The selected tool has no model-supplied executable parameters.
class Ci::CombinedReply
  attr_reader :text, :call, :problem

  def self.request!(request, tools, demonstration: nil)
    names = tools.map { |entry| entry.dig(:function, :name) }
    registry = tools.map { |entry| entry[:function].values_at(:name, :description).join(" — ") }.join("\n")
    request[:format] = {
      type: "object", additionalProperties: false, required: %w[outil phrase],
      properties: { outil: { type: "string", enum: names }, phrase: { type: "string" } }
    }
    instruction = if demonstration
      "C’est la démonstration. Dans phrase, explique la question de départ et donne explicitement la réponse exacte « #{demonstration} ». Ne demande aucun nouveau geste."
    else
      "Dans phrase, donne une seule consigne courte qui correspond au matériel choisi. L’atelier va s’afficher. N’invente aucun geste déjà fait et ne donne pas la réponse."
    end
    request[:messages].last[:content] += "\nAteliers disponibles\n#{registry}\n" \
      "Réponds par un seul objet JSON. Choisis outil dans cette liste. Parle directement à l’enfant en français. #{instruction}"
  end

  def initialize(message)
    @text = ""
    return @problem = "Appel supplémentaire interdit" if message["tool_calls"].present?
    data = JSON.parse(message.fetch("content", "").to_s)
    unless data.is_a?(Hash) && data.keys.sort == %w[outil phrase] && data["outil"].is_a?(String) &&
        data["phrase"].is_a?(String) && data["phrase"].strip.present?
      @problem = "Atelier ou phrase manquant"
      return
    end
    @call = [{ "function" => { "name" => data.fetch("outil"), "arguments" => {} } }]
    @text = data.fetch("phrase").strip
  rescue JSON::ParserError
    @problem = "Réponse conjointe illisible"
  end
end
