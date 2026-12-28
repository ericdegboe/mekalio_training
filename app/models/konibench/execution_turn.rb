module Konibench
  class ExecutionTurn < ApplicationRecord
    belongs_to :execution

    # PostgreSQL calls the provider key cache_key. Leave Rails' own cache_key
    # reader intact and use provider_cache_key to read or write the provider’s cache identifier.
    alias_attribute :provider_cache_key, :cache_key

    def self.instance_method_already_implemented?(name)
      name.to_s == "cache_key" || super
    end
  end
end
