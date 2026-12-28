require "open3"
require "tmpdir"
require_relative "konibench_setup"

module KonibenchRunSetup
  include KonibenchSetup

  def with_export(audit: false)
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    prepare_banks
    Dir.mktmpdir("kb-step2-", Rails.root.join("tmp")) do |dir|
      @dir = Pathname.new(dir)
      simulate
      simulate("--audit") if audit
      yield
    end
  end

  def simulate(*args)
    script = Rails.root.join("test/support/konibench_offline_run.py")
    _, errors, result = Open3.capture3("python3", "-B", script.to_s, @dir.to_s, *args)
    assert result.success?, errors.last(1500)
  end

  def import_campaign(**args)
    ::Konibench::RunImporter.new(dir: @dir, code: "KB-V2-001", name: "Évaluation primaire · Série 01",
      scope: "test_240", **args).run!
  end

  def read_file(name)
    JSON.parse(@dir.join("#{name}.json").read)
  end

  def change_file(name)
    content = read_file(name)
    yield content
    @dir.join("#{name}.json").write(JSON.generate(content))
  end

  def session_execution
    ::Konibench::Execution.joins(:scenario, :tutor_model).find_by!(mode: "app",
      konibench_models: { code: "mistral_5_flash" }, konibench_scenarios: { scenario_code: "KB2-M-CE2-P05-SEAN" })
  end
end
