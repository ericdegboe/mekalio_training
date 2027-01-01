# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      module GeometryLayout
        DRAWINGS = {
          LineDrawing => %w[line_type straight_path connect paths bearing rays],
          LineRelation => %w[relation match_lines through],
          FrameDrawing => %w[corners frame kin join across cross],
          Midpoint => %w[mid_mark mid_test mid_build dresser_la_mediatrice],
          ClockAngles => %w[angle_class angle_match angle_copy],
          RightCorner => %w[right_test right_draw right_turn],
          CircleGrid => %w[compass_draw circle_middle],
          CircleSegments => %w[circle_lines],
          ParallelLines => %w[ligne_horizontale ligne_verticale ligne_inclinee],
          Protractor => %w[degre_droite degre_gauche degre_tracer partager_un_angle],
          Triangle => %w[triangle_reports triangle_trois triangle_coin],
          Quadrilateral => %w[quad_base quad_angle quad_carre placer_le_sommet],
          AngleSum => %w[demi_tour angle_restant angle_exterieur],
          Altitude => %w[choisir_le_trace prolonger_le_cote comparer_les_traces],
          Diagonals => %w[controler_le_milieu],
          PolygonDrawing => %w[placer_les_sommets verifier_la_regularite verifier_le_partage],
          AreaModel => %w[direct_area shared_area compound_area rectangle_entier rectangle_decimal rectangle_unites
                          recomposer hauteur_para para_decimal deux_triangles hauteur_triangle triangle_decimal
                          reconnaitre_bases lire_hauteur retrouver_trapeze partager_cadre distinguer_diagonales controler_losange],
          DiskMeasure => %w[tour_simple tour_mesure tour_bord distinguer_disque convertir_rayon relier_tour_aire
                            fraction_tour fermer_portion partager_disque fraction_decimale],
          CompositeArea => %w[distinguer_joint suivre_decoupe separer_arc_joint],
          ScaledArea => %w[agrandir_deux_sens raisonner_rapport passer_aire_reelle]
        }.freeze
        SKETCHES = FamilyIndex.build(DRAWINGS)

        TYPES = {
          "geometry.contour" => Perimeter, "geometry.grid" => Tiling, "geometry.hundred" => Tiling,
          "geometry.squares" => SquareGrid
        }.freeze

        def self.for(page, material)
          case material.display
          when "geometry.plane", "geometry.protractor", "geometry.schematic", "geometry.segment", "geometry.circle"
            drawing(page)
          when "geometry.transform"
            return Fold if page.template.start_with?("fold_")
            return Resizing if %w[garder_un_facteur tester_les_angles transformer_les_details].include?(page.template)

            Movement
          when "geometry.lengths"
            page.template.include?("ruler") ? Ruler : Lengths
          when "geometry.rectangle_grid"
            page.template == "area_scale" ? Tiling : GridProduct
          else TYPES.fetch(material.display)
          end
        end

        def self.drawing(page)
          case page.template
          when "classer_sans_exclure" then page.columns.first == "AO" ? Diagonals : Quadrilateral
          when "distinguer_les_partages" then page.rows.first[1] == "Segment" ? Midpoint : Protractor
          else SKETCHES.fetch(page.template)
          end
        end
      end
    end
  end
end
