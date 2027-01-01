# frozen_string_literal: true

module MekaV2
  module Pupil
    module Illustrations
      # Resolve public nouns and visible attributes, independently of exercise
      # codes, answer order and revision. Unsupported combinations stay native.
      class Objects
        include Drawing

        NOUNS = {
          "chat" => "chat-uni-ouverts", "gobelet" => "gobelet-tasse", "chapeau" => "chapeau-sans-ruban",
          "epi-de-mais" => "epi-mais",
          "poisson-tachete" => "poisson-taches-bouche-fermee-grande-queue",
          "poisson-raye" => "poisson-rayures-bouche-fermee-grande-queue",
          "poisson-uni" => "poisson", "perle-doree" => "perle-dore-ronde"
        }.freeze
        DEFAULTS = {
          "panier" => "sans-ruban", "poisson" => "grande-queue",
          "chapeau" => "sans-ficelle", "tasse" => "avec-anse"
        }.freeze
        # [top, canvas size] compensates for padding and the eraser.
        # Both short pencils span y=84..148, both long ones y=19..148.
        PENCIL_BOUNDS = {
          "court-avec-gomme" => [44, 140], "court-sans-gomme" => [38, 160],
          "long-avec-gomme" => [7, 150], "long-sans-gomme" => [6, 160]
        }.freeze

        def self.noun(text)
          key = text.parameterize.sub(/\A(?:un|une|des|le|la|les)-/, "")
          NOUNS.fetch(key, key)
        end

        def object(text)
          key = self.class.noun(text)
          case key
          when /\A(?:petit-|grand-)?bloc-/ then block(key.split("-").without("bloc"))
          when /\Abol-(plein|vide)-/ then bowl(key)
          when /\Apagne-/ then cloth(key.delete_prefix("pagne-"))
          when /\Asac-(avec|sans)-/ then bag(key.delete_prefix("sac-").split("-et-").map { |word| trait(word) })
          else single(key)
          end
        end

        def described(noun, descriptions)
          key = noun.parameterize
          traits = descriptions.map { |description| trait(description) }
          return block(traits) if key == "bloc"
          return cloth(traits.join("-")) if key == "pagne"
          return bag(traits) if key == "sac"
          return cat(traits) if key == "chat"
          return pencil(traits) if key == "crayon"

          traits << DEFAULTS[key] if traits.size == 2 && DEFAULTS.key?(key)
          # The model and its distractors must share the same accessory.
          # Mixing a studio variant and an overlay would give an extra clue.
          case [key, *traits]
          in ["panier", handle, fruit, "avec-ruban"]
            frame(layer("panier-#{handle}-#{fruit}-sans-ruban"), layer(:ribbon, 46, 84, 68, 56))
          in ["chapeau", decoration, ribbon, "avec-ficelle"]
            frame(layer(:chin_strap), layer("chapeau-#{decoration}-#{ribbon}-sans-ficelle"))
          in ["tasse", pattern, "avec-cuillere", handle]
            frame(layer("tasse-#{pattern}-sans-cuillere-#{handle}"), layer(:spoon_handle, 79, 23, 26, 60))
          else
            single([key, *traits].join("-"))
          end
        end

        private

        def trait(word)
          word.parameterize.sub(/\A(?:poil|yeux|des|du|une|un|a|de-la)-/, "")
            .sub(/\A(avec)-(?:un|une|des)-/, '\1-').sub(/\Asans-rayures\z/, "uni")
        end

        def block(words)
          parts = words.without("a")
          shape = parts.find { |part| %w[carre rond triangulaire].include?(part) }
          size = parts.find { |part| %w[petit grand].include?(part) } || "grand"
          pattern = parts.without(shape, size).presence&.join("-") || "uni"
          single("bloc-#{shape}-#{size}-#{pattern}")
        end

        def bowl(key)
          name = key.sub("-a-", "-").delete_suffix("-uni")
          return single(:striped_bowl) if name == "bol-vide-rayures"
          # The plain studio series has a wider transparent margin.
          return frame(layer(name, -36, -36, 232, 232)) if %w[bol-plein bol-vide].include?(name)

          single(name)
        end

        def pencil(traits)
          variant = traits.join("-")
          top, size = PENCIL_BOUNDS[variant]
          return unless size

          frame(layer("crayon-#{variant}", (160 - size) / 2, top, size, size))
        end

        def cloth(description)
          key = description.delete_prefix("a-").sub("avec-des-franges", "franges").sub("avec-franges", "franges")
          if key.end_with?("-avec-un-ruban")
            return frame(layer("pagne-#{key.split('-').first}-sans-franges"), layer(:ribbon, 49, 18, 62, 44))
          end
          single("pagne-#{key}")
        end

        def bag(traits)
          pocket, accessory, handle = traits
          if accessory == "avec-ballon"
            return frame(layer("sac-#{pocket}-sans-gourde-sans-poignee", 0, 10, 136, 136),
              layer("ballon", 95, 87, 65, 65))
          end
          name = "sac-#{pocket}-#{accessory}"
          return single("#{name}-sans-poignee") if !handle || handle == "sans-poignee"
          return unless handle == "avec-poignee"

          frame(layer(:handle, 58, 0, 43, 29), layer("#{name}-sans-poignee"))
        end

        def cat(traits)
          coat, eyes, collar = traits
          name = "chat-#{coat}-#{eyes}"
          return single(name) if !collar || collar == "sans-collier"
          return unless collar == "avec-collier"

          frame(layer(name), layer(:collar, 48, 60, 40, 16))
        end
      end
    end
  end
end
