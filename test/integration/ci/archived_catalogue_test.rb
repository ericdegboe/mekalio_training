# frozen_string_literal: true

require "test_helper"
require "active_support/testing/constant_stubbing"

class Ci::ArchivedCatalogueTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::ConstantStubbing

  setup do
    email = "archive-test@example.invalid"
    post ci_familles_path, params: { email: email, password: "uniquement-pour-test", consent: "1" }
    post ci_enfants_path, params: { nickname: "Awa", avatar: 1, grade: "CM2" }
    @child = Ci::Family.find_by!(email: email).children.sole
    @base = ci_child_path(@child)
  end

  test "family and parent history survive while every former lesson route is retired" do
    stub_const(Ci::LessonsController, :HISTORICAL_CATALOGUE_ENABLED, false) do
      progress = @child.reload.progress.deep_dup
      assert_no_difference "Ci::Attempt.count" do
        get @base, params: { exemple: "mangues", formats: "1", replay: "2" }
        assert_response :success
        assert_select "main h1", "Les exercices sont en préparation"
        assert_select "main a[href=?]", ci_root_path
        assert_select "#lesson,script[src*='lesson.js']", count: 0
        refute_includes response.body, "CIExample"
        get ci_parent_path
        assert_response :success
        assert_select "form[action=?]", ci_parent_path

        %w[parcours programme programme/CM2-M01 programme/CM2-M01/pratique maths lecture pensee].each do |suffix|
          get "#{@base}/#{suffix}", params: { replay: 1, exemples_v2: 1 }, as: :json
          assert_response :gone
          assert_empty response.body
        end
        %w[maths/reponse lecture/atelier pensee/reviser programme/CM2-M01 programme/CM2-M01/pratique].each do |suffix|
          post "#{@base}/#{suffix}", params: { command: "skip", replay: 1 }, as: :json
          assert_response :gone
          assert_empty response.body
        end
        assert_equal progress, @child.reload.progress
      end
    end
  end

  test "only the independent local examples remain available with family and grade checks" do
    stub_const(Ci::LessonsController, :HISTORICAL_CATALOGUE_ENABLED, false) do
      get @base, params: { exemples_v2: 1, exemple: "fleche", formats: 1 }
      assert_select "#lesson[data-example-series='CM2-V2']"
      refute_includes response.body, "CIExample"
      path = "#{@base}/programme/CM2-V2/pratique"
      get path, as: :json
      assert_response :success
      assert_equal 12, response.parsed_body.fetch("total")
      post path, params: { command: "skip", turn: response.parsed_body.fetch("turn") }, as: :json
      assert_response :success
      assert_equal ["CM2-V2"], @child.reload.progress.fetch("practice").keys
      @child.update!(progress: {})
      get path, as: :json
      assert_response :gone
      get "/app/enfants/0/programme/CM2-V2/pratique", as: :json
      assert_response :not_found
      post ci_deconnexion_path
      get path, as: :json
      assert_response :unauthorized
    end
  end
end
