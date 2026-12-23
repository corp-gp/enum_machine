# frozen_string_literal: true

module EnumMachine
  module DriverSimpleClass
    # include EnumMachine[
    #   state: { enum: %w[choice in_delivery], i18n_scope: 'line_item.state' },
    #   color: { enum: %w[red green yellow] },
    #   type:  { enum: %w[CartType BookmarkType] },
    # ]
    def self.call(args)
      Module.new do
        define_singleton_method(:included) do |klass|
          args.each do |attr, params|
            enum_values     = params.fetch(:enum)
            i18n_scope      = params.fetch(:i18n_scope, nil)
            value_decorator = params.fetch(:value_decorator, nil)

            if defined?(ActiveRecord) && klass <= ActiveRecord::Base
              klass.enum_machine(attr, enum_values, i18n_scope: i18n_scope, value_decorator: value_decorator)
            else
              enum_class = EnumMachine.enum(enum_values, i18n_scope: i18n_scope, value_decorator: value_decorator)
              define_methods = BuildEnumDecorator.call(attr, strict_enum_value: true)

              klass.prepend(define_methods)
              klass.const_set(attr.to_s.upcase, enum_class)
            end
          end
        end
      end
    end
  end
end
