# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only local, non-persistent replays may use the signed workshop boards.
    # Their presence here grants neither training rights nor pupil access.
    module Workshop
      PILOTS = {
        "P03" => ["M-CI-N07-COLONNES", "Dizaines et unités", :places],
        "P06" => ["R-CI-D06-E01", "Deux lettres dans l’ordre", :letters],
        "P11" => ["M-CP2-C02-SOMME1", "Les bâtonnets d’Aïssatou", :bundles],
        "P18" => ["R-CP2-T02-E05", "Deux consignes", :directions],
        "P22" => ["M-CE1-M06-JOURS1", "Les jours de mars", :calendar],
        "P29" => ["CE1-CT-OPINIONA", "Après la danse", :opinion],
        "P35" => ["M-CE2-N07-COMPARER1", "Les deux rubans", :ribbons],
        "P38" => ["R-CE2-T02-E02", "Jour et atelier", :timetable],
        "P44" => ["M-CM1-G03-ARC2", "Le triangle au compas", :triangle],
        "P50" => ["CM1-CT-REASONA", "Le sac et la règle", :reasoning],
        "P57" => ["R-CM2-L05-E03", "Les trois enfants", :portraits],
        "P60" => ["CM2-CT-HEADLINEB", "Un titre fidèle", :headline]
      }.freeze
      KINDS = PILOTS.values.to_h { |code, _, kind| [code, kind] }.freeze

      def self.support_for(task, study, theme: "light")
        return unless Rails.env.local? && study.new_record? && !study.resolved_variant

        exercise = task.exercise
        kind = KINDS[exercise.code]
        return unless kind && TrainingPolicy.proposal["exercises"][exercise.code] == exercise.revision

        page = NotebookRegistry.resolve(task)
        if NotebookRegistry::PAGES.key?(kind)
          return unless page == kind
        elsif page == :decoding && NotebookRegistry.current?(exercise)
          kind = page
        else
          return Support.new(task, study, kind: kind, theme: theme)
        end
        AdaptiveSupport.new(task, study, kind: kind, theme: theme)
      rescue ReviewEvidence::Invalid
        nil
      end
    end
  end
end
