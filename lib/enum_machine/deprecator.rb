# frozen_string_literal: true

require "singleton"
require "active_support/deprecation"

module EnumMachine
  class Deprecator < ActiveSupport::Deprecation
    include Singleton

    def initialize
      super("1.0", "EnumMachine")
    end

    def check_active_record_marshalling!
      return unless defined?(ActiveRecord)
      return if ActiveRecord.respond_to?(:marshalling_format_version) && ActiveRecord.marshalling_format_version.to_f >= 7.1

      warn(
        "ActiveRecord.marshalling_format_version < 7.1 is deprecated in EnumMachine: " \
        "cached enum values become unfrozen after Marshal.load. " \
        "Update Rails config.load_defaults to 7.1+.",
      )
    end
  end
end
