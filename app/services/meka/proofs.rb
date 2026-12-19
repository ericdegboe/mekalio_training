# frozen_string_literal: true
# Opérations sur données approuvées. Aucun code ni formule textuelle ne sont exécutés.
require "json"
require_relative "input"

module Meka
  module Proofs
    module_function

    def valid_division?(a, b, q, r)
      [a, b, q, r].all? { |v| v.is_a?(Integer) } &&
        a >= 0 && b.positive? && q >= 0 && r >= 0 && r < b && q * b + r == a
    end

    # Propager l'orientation de chaque carré lors de rotations d'un quart de tour.
    # Deux faces de même normale se superposeraient une fois le patron replié.
    def cube?(cells)
      return false unless cells.uniq.size == 6 && cells.length == 6
      queue = [cells.first]
      bases = { cells.first => [[1, 0, 0], [0, 1, 0], [0, 0, 1]] }
      until queue.empty?
        x, y = queue.shift
        u, v, n = bases.fetch([x, y])
        neighbors = {
          [x + 1, y] => [n.map(&:-@), v, u], [x - 1, y] => [n, v, u.map(&:-@)],
          [x, y + 1] => [u, n.map(&:-@), v], [x, y - 1] => [u, n, v.map(&:-@)]
        }
        neighbors.each do |coord, base|
          next unless cells.include?(coord)
          if bases.key?(coord)
            return false unless bases[coord] == base
            next
          end
          bases[coord] = base
          queue << coord
        end
      end
      bases.values.map(&:last).uniq.size == 6
    end

    def placements(data)
      raise ArgumentError, "Grille manquante" unless data.is_a?(Hash)
      width, height = data.fetch_values("columns", "rows")
      raise ArgumentError unless [width, height].all? { |n| n.is_a?(Integer) && n.between?(1, 100) }
      cells = (0...width).to_a.product((0...height).to_a)
      squares = data.fetch("squares")
      raise ArgumentError, "Patron hors grille" unless squares.is_a?(Array) && squares.size == 5 &&
        squares.uniq == squares && (squares - cells).empty?
      (cells - squares).select { |c| cube?(squares + [c]) }.sort
    end

    SIGNS = { "add" => "+", "mul" => "×", "div" => "÷", "sub" => "−" }.freeze
    def measure(n, unit) = Units.measure(n, unit)
    def convert(q, unit) = Units.convert(q, unit)
    def combine(op, a, b) = Units.combine(op, a, b)

    def expression_model(node, context)
      case node.keys.sort
      when ["param"]
        p = context[:params].fetch(node["param"])
        { "value" => p.fetch("value"), "unit" => p.fetch("unit") }
      when ["constant"]
        node["constant"]
      when ["cell"]
        i, j = node["cell"]
        table = context[:support]
        { "value" => table["rows"].fetch(i).fetch(j), "unit" => table["units"].fetch(j) }
      when ["field", "question"]
        id, key = node.fetch_values("question", "field")
        field = context.fetch(:entries).fetch(id).dig("public", "fields").find { |f| f["id"] == key }
        unit = field.fetch("unit")
        value = convert(context.fetch(:parents).fetch(id).fetch(key), unit)
        { "value" => value.to_s, "unit" => unit }
      when ["args", "op"]
        { "operator" => SIGNS.fetch(node["op"]), "operands" => node.fetch("args").map { |n| expression_model(n, context) } }
      else
        raise ArgumentError, "Terme sans représentation explicite"
      end
    end

    # Les références entre questions se résolvent sur le document entier,
    # y compris lorsque les pages arrivent dans le désordre.
    def ordered(items)
      index = indexed(items)
      pending, successors, ready = {}, Hash.new { |h, k| h[k] = [] }, []
      index.each do |key, item|
        parents = item.fetch("depends_on")
        raise ArgumentError, "Dépendance répétée" unless parents.uniq == parents
        parents.each do |id|
          raise ArgumentError, "Parent absent #{id}" unless index.key?(id)
          successors[id] << key
        end
        pending[key] = parents.size
        ready << key if parents.empty?
      end
      ready.each do |key|
        successors[key].each { |child| ready << child if (pending[child] -= 1).zero? }
      end
      raise ArgumentError, "Dépendance circulaire" unless ready.size == items.size
      ready.map { |id| index.fetch(id) }
    end

    def propagate(item, registry)
      parents = item.fetch("depends_on").map { |id| registry.fetch(id) }
      suspended = parents.select { |p| p.dig("revision", "status") == "bloque" }
      return if suspended.empty? || item.dig("revision", "status") == "bloque"
      source = { "review" => item["revision"].dup, "controls" => item["private"]["controls"].map(&:dup) }
      item["revision"].merge!("before_suspension" => source, "status" => "bloque", "conflict" => suspended.first.dig("revision", "conflict"),
        "blocked_by" => suspended.map { |p| p["id"] })
      item["private"]["controls"].each do |c|
        c.replace("mode" => "interdit", "rule" => "conflit_source", "field" => c.fetch("field"),
                  "reference" => nil, "evidence" => "Dépendance suspendue")
      end
    end

    def evaluate(node, context, depth = 0)
      raise ArgumentError, "Formule trop profonde" if depth > 16
      case node.keys.sort
      when ["param"]
        p = context.fetch(:params).fetch(node["param"])
        measure(p.fetch("value"), p.fetch("unit"))
      when ["constant"]
        measure(node["constant"], nil)
      when ["cell"]
        table = context.fetch(:support)
        i, j = node["cell"]
        raise ArgumentError unless table && table["type"] == "tableau" && [i, j].all? { |k| k.is_a?(Integer) && k >= 0 }
        measure(table.fetch("rows").fetch(i).fetch(j), table.fetch("units").fetch(j))
      when ["field", "question"]
        context.fetch(:parents).fetch(node["question"]).fetch(node["field"])
      when ["args", "op"]
        args, op = node.fetch_values("args", "op")
        raise ArgumentError unless args.size == 2 || (%w[add mul].include?(op) && args.size.between?(2, 32))
        args.map { |a| evaluate(a, context, depth + 1) }.reduce { |a, b| combine(op, a, b) }
      else
        raise ArgumentError, "Expression inconnue"
      end
    end

    # Ajouter d'abord les mois civils (fin du mois si nécessaire), puis les jours.
    def calendar_result(offset, params)
      raise ArgumentError unless offset.is_a?(Hash) && offset.keys.sort == %w[days months start]
      start, months, days = offset.fetch_values("start", "months", "days").map { |id| params.fetch(id) }
      day, month, year = Input.calendar(start.fetch("value"))
      raise ArgumentError, "Date initiale incomplète" unless year && start["unit"].nil?
      raise ArgumentError unless months["unit"] == "mois" && days["unit"] == "jours"
      m, d = months.fetch("value"), days.fetch("value")
      raise ArgumentError unless [m, d].all?(Integer)
      date = (Date.new(year, month, day, Date::GREGORIAN) >> m) + d
      [date.day, date.month, date.year]
    end

    def compute(control, context, field, printed)
      case control.fetch("rule")
      when "formule"
        convert(evaluate(control.fetch("formula"), context), field.fetch("unit"))
      when "expression_structuree"
        f = control.fetch("formula")
        # L’unité de sortie contraint le résultat, jamais les facteurs.
        convert(evaluate(f, context), field.fetch("unit"))
        expression_model(f, context)
      when "pliage_cube"
        placements(context.fetch(:support))
      when "choix_unique"
        choices = field.fetch("options")
        raise ArgumentError unless choices.all? { |v| v.is_a?(String) && !v.strip.empty? && v.strip == v }
        raise ArgumentError unless choices.uniq.size == choices.size && choices.include?(printed)
        printed
      when "date_calendaire"
        date = Input.calendar(printed) || raise(ArgumentError, "Date source invalide")
        if control.key?("calendar_offset") && calendar_result(control["calendar_offset"], context.fetch(:params)) != date
          raise ArgumentError, "Décalage calendaire incohérent"
        end
        date
      when "ordre", "selection_multiple", "passage"
        if field.key?("selection_count")
          raise ArgumentError unless control["rule"] == "passage" && printed.is_a?(Array) &&
            field["selection_count"] == printed.size
        end
        options = field.fetch("options")
        indexed = field["indexing"] == "position_zero"
        raise ArgumentError if !indexed && options.uniq.size != options.size
        domain = indexed ? options.each_index.to_a : options
        raise ArgumentError unless printed.is_a?(Array) && printed.any? && printed.uniq == printed && (printed - domain).empty?
        raise ArgumentError if control["rule"] == "ordre" && printed.size != domain.size
        printed
      else
        raise ArgumentError, "Règle inconnue"
      end
    end

    def validate_tables(supports)
      supports.each_value do |t|
        next unless t.fetch("type") == "tableau"
        width = t.fetch("columns").size
        raise ArgumentError unless width == t.fetch("units").size && t.fetch("rows").all? { |l| l.size == width }
        cells = t.fetch("missing_cells")
        raise ArgumentError unless cells.uniq.size == cells.size
        cells.each do |i, j|
          raise ArgumentError, "Case cible remplie ou hors limites" unless i.between?(0, t["rows"].size - 1) &&
            j.between?(0, width - 1) && t["rows"][i][j].nil?
        end
        t["merged_cells"].each do |region|
          i, first_col, last_col = region.fetch_values("row", "start", "end")
          raise ArgumentError unless i.between?(0, t["rows"].size - 1) && first_col.between?(0, last_col) && last_col < width
          raise ArgumentError if cells.any? { |r, c| r == i && c.between?(first_col, last_col) }
        end
      end
    end

    MODE_KEYS = { "automatique" => "automatic", "interdit" => "forbidden", "revue" => "review" }.freeze
    FIELD_TYPES = {
      "formule" => %w[entier decimal fraction], "expression_structuree" => ["expression"],
      "pliage_cube" => ["case_grille"], "choix_unique" => ["choix"],
      "ordre" => ["ordre"], "selection_multiple" => ["selection_multiple"],
      "passage" => ["passage"], "date_calendaire" => ["date_calendaire"]
    }.transform_values(&:freeze).freeze
    OPERATION_NAMES = {
      "sub" => "soustraction", "mul" => "multiplication", "add" => "addition", "div" => "division"
    }.freeze

    def indexed(items)
      index = items.to_h { |item| [item.fetch("id"), item] }
      raise ArgumentError, "Identifiant en double" unless index.size == items.size
      index
    end

    def verify_link(control, controls)
      return unless control.key?("linked_expression")
      raise ArgumentError unless control["rule"] == "choix_unique"
      linked = controls.find do |other|
        other["field"] == control["linked_expression"] && other["rule"] == "expression_structuree" &&
          other["mode"] == "automatique"
      end
      operation = linked && OPERATION_NAMES.fetch(linked.dig("formula", "op"))
      raise ArgumentError, "Choix en contradiction avec l’écriture" unless operation == control.fetch("reference")
    end

    def verify_result(control, context, field, printed, scope)
      rule = control.fetch("rule")
      reference = control.fetch("reference")
      raise ArgumentError unless FIELD_TYPES.fetch(rule).include?(field.fetch("type")) && !reference.nil?
      support = context[:support]
      if support && (support["reference_only"] || support["type"] == "image_support")
        raise ArgumentError, "Support manquant pour le contrôle automatique"
      end

      result = compute(control, context, field, printed)
      case rule
      when "formule"
        raise ArgumentError, "Écart de référence" unless result == Input.number(reference, field)
        options = field.fetch("options")
        if options.any? && options.count { |s| Input.number(s, field) == result } != 1
          raise ArgumentError, "Valeur absente ou option ambiguë"
        end
        missing = scope == "sans_corrige" && printed.nil?
        raise ArgumentError, "Écart imprimé" unless missing || result == Input.number(printed, field)
      when "date_calendaire"
        raise ArgumentError, "Date de référence incohérente" unless result == Input.calendar(reference)
      when "expression_structuree"
        tree, = Input.parse_input(result)
        expected = tree && Input.evaluate(tree).first
        unless expected && [reference, printed].all? { |value| Input.expression(value, field, model: tree) == expected }
          raise ArgumentError, "Expression imprimée contradictoire"
        end
        control["model"] = result
      else
        raise ArgumentError, "Écart de référence" unless result == reference
      end
      result
    end

    # Les données des contrôles, jamais la réponse de l'enfant, fournissent les
    # valeurs utilisées par les formules des questions suivantes.
    def check_item(item, context, values, stats)
      id, public, private_data = item.fetch_values("id", "public", "private")
      fields = indexed(public.fetch("fields"))
      controls = private_data.fetch("controls")
      source = private_data.fetch("source")
      answers = source.fetch("expected")
      raise ArgumentError unless fields.any? && fields.keys.sort == answers.keys.sort
      raise ArgumentError unless controls.map { |c| c.fetch("field") }.sort == fields.keys.sort

      blocked = item.dig("revision", "status") == "bloque"
      status = blocked ? "forbidden_items" : "fully_structured"
      controls.each do |control|
        key, mode, reference = control.fetch_values("field", "mode", "reference")
        raise ArgumentError unless (mode == "interdit") == blocked
        stats[:fields][MODE_KEYS.fetch(mode)] += 1
        if mode != "automatique"
          raise ArgumentError unless reference.nil?
          status = "review_needed" unless blocked
          next
        end

        raise ArgumentError if public.dig("data", "image_required")
        field = fields.fetch(key)
        printed = answers.fetch(key)
        result = verify_result(control, context, field, printed, source["answer_scope"])
        verify_link(control, controls)
        if control["rule"] == "formule"
          values[key] = measure(result, field.fetch("unit"))
        elsif source["answer_scope"] == "une_possibilite"
          raise ArgumentError unless result.is_a?(Array) && result.include?(printed)
          stats[:multiple_solutions][id] = result
        end
      rescue ArgumentError => e
        raise ArgumentError, "#{id} / #{key} · #{e.message}"
      end
      stats[:exercise_statuses][status] += 1
    end

    def compiler(batch)
      raise ArgumentError, "Version d’ingestion inconnue" unless batch.fetch("schema") == "meka.ingestion/2"
      raise ArgumentError unless batch.fetch("projection_allowed") == false && batch.fetch("training_allowed") == false
      supports = indexed(batch.fetch("supports"))
      validate_tables(supports)
      values, entries = {}, {}
      stats = { fields: Hash.new(0), exercise_statuses: Hash.new(0), multiple_solutions: {} }

      # Travailler sur une copie pour conserver intégralement le relevé reçu.
      ordered(JSON.parse(JSON.generate(batch.fetch("exercises")))).each do |item|
        propagate(item, entries)
        id = item.fetch("id")
        raise ArgumentError unless batch.fetch("document") == item.fetch("origin").fetch("document")
        data = item.fetch("public").fetch("data")
        raise ArgumentError, "Donnée source illisible" if data["prompt_state"] == "illisible"
        support = item["support"] && supports.fetch(item["support"])
        if (cell = data["cell"])
          raise ArgumentError unless support && support.fetch("missing_cells").include?(cell)
        end

        state = item.dig("revision", "status")
        raise ArgumentError unless %w[bloque a_relire valide].include?(state)
        parents = state == "bloque" ? {} : item.fetch("depends_on").to_h { |pid| [pid, values.fetch(pid)] }
        context = { entries: entries, params: indexed(data.fetch("parameters")), parents: parents, support: support }
        values[id] = {}
        check_item(item, context, values[id], stats)
        entries[id] = item
      end
      [entries, stats]
    rescue KeyError, IndexError => e
      raise ArgumentError, "Référence documentaire invalide · #{e.message}"
    end
  end
end
