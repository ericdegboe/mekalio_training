# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      module SolidLayout
        DRAWINGS = {
          Silhouette => %w[solid_or_flat outline_name turn_match],
          Stamp => %w[print_face count_sides match_face],
          SolidParts => %w[spot parts edges],
          SolidProfile => %w[compter_les_elements chercher_les_bases croiser_les_indices],
          BoxNet => %w[cube_net box_net patron_cube patron_cotes patron_jonction],
          CanNet => %w[can_net],
          PrismNet => %w[lire_la_bande aligner_les_bords placer_les_bases],
          PyramidNet => %w[reperer_la_base raccorder_les_aretes verifier_la_fermeture],
          Layers => %w[couche_simple couche_mesure placer_boites limiter_rangement choisir_orientation],
          BoxMeasure => %w[cube_interieur pave_entier pave_decimal trier_faces_cube mesurer_faces_pave
                           compter_parois diviser_par_base relier_volume_litres recomposer_hauteur],
          Cylinder => %w[former_base_cylindre empiler_disques lire_niveau_cylindre derouler_cylindre compter_disques convertir_paroi],
          Prism => %w[repeter_base orienter_hauteur mesurer_prisme]
        }.freeze
        TYPES = FamilyIndex.build(DRAWINGS)

        def self.for(page) = TYPES.fetch(page.template)
      end
    end
  end
end
