ENV["RAILS_ENV"] = "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    raise "Base de test incorrecte" unless ApplicationRecord.connection.current_database == "meka_v2_test"
    parallelize(workers: 1)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
