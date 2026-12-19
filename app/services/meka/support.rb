# frozen_string_literal: true

module Meka
  # Both standalone exercises and whole pages use precisely the same
  # projection. Source coordinates, teacher notes and marks stay private.
  module Support
    module_function

    def project(raw)
      return raw if raw.is_a?(String) && raw.present?
      raise ArgumentError unless raw.is_a?(Hash)
      data = raw.deep_symbolize_keys
      view = data.slice(:id, :title, :type)
      raise ArgumentError unless view.size == 3 && view.values.all? { |v| v.is_a?(String) && v.present? }
      case data[:type]
      when "texte_partage"
        raise ArgumentError if data[:reference_only] || !data[:text].is_a?(String) || data[:text].blank?
        view.merge(text: data[:text])
      when "grille"
        w, h = data.values_at(:columns, :rows)
        raise ArgumentError unless [w,h].all? { |v| v.is_a?(Integer) && v.between?(1,100) } &&
          data[:indexing] == 0 && data[:origin] == "haut_gauche" && positions?(data[:squares], w, h)
        view.merge(data.slice(:columns, :rows, :squares, :indexing, :origin))
      when "tableau"
        columns, rows, units = data.values_at(:columns, :rows, :units)
        raise ArgumentError unless columns.is_a?(Array) && columns.any? && columns.all?(String) &&
          units.is_a?(Array) && units.size == columns.size && units.compact.all?(String) &&
          rows.is_a?(Array) && rows.any? && rows.all? { |r|
            r.is_a?(Array) && r.length == columns.size && r.all? { |v| v.nil? || v.is_a?(String) || v.is_a?(Integer) }
          } && positions?(data[:missing_cells],rows.size,columns.size) &&
          data[:missing_cells].all? { |i,j| rows[i][j].nil? } && data[:indexing] == "ligne_colonne_base_zero"
        spans = data.fetch(:merged_cells).map do |span|
          raise ArgumentError unless span.is_a?(Hash)
          start, last, row = span.values_at(:start,:end,:row)
          raise ArgumentError unless [start,last,row].all?(Integer) && start.between?(0,last) && last < columns.size && row.between?(0,rows.size-1)
          span.slice(:row,:start,:end)
        end
        view.merge(data.slice(:columns, :rows, :missing_cells, :indexing, :units)).merge(merged_cells: spans)
      else
        raise ArgumentError, "Support non disponible"
      end
    end

    def positions?(pairs, first, second)
      pairs.is_a?(Array) && pairs.uniq == pairs && pairs.all? do |pair|
        pair.is_a?(Array) && pair.size == 2 && pair.all?(Integer) &&
          pair.first.between?(0, first-1) && pair.last.between?(0, second-1)
      end
    end
  end
end
