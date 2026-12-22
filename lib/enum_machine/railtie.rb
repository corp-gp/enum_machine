# frozen_string_literal: true

require_relative "deprecator"

module EnumMachine
  class Railtie < Rails::Railtie
    initializer "enum_machine.deprecator" do |app|
      app.deprecators[:enum_machine] = Deprecator.instance if app.respond_to?(:deprecators)
    end

    config.after_initialize do
      Deprecator.instance.check_active_record_marshalling!
    end
  end
end
