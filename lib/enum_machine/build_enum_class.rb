# frozen_string_literal: true

module EnumMachine
  module BuildEnumClass
    def self.call(enum_values:, i18n_scope:, value_class:, machine: nil)
      aliases = machine&.instance_variable_get(:@aliases) || {}

      Class.new do
        const_set(:VALUE_CLASS, value_class)

        define_singleton_method(:machine) { machine } if machine
        values = enum_values.map { value_class.new(_1).freeze }.freeze
        define_singleton_method(:values) { values }

        value_attribute_mapping = values.to_h { [_1.to_s, _1] }.freeze
        define_singleton_method(:value_attribute_mapping) { value_attribute_mapping }
        define_singleton_method(:[]) { |enum_value| value_attribute_mapping[enum_value.to_s] }

        define_singleton_method(:enum_decorator) do
          @enum_decorator ||= BuildEnumClass.build_enum_decorator(self, Inflector.underscore(Inflector.demodulize(name)))
        end

        # dry-types type for the enum, see EnumMachine::DryTypes
        define_singleton_method(:dry_type) do |only: nil, except: nil|
          DryTypes.build(self, only: only, except: except)
        end

        if i18n_scope
          def self.values_for_form(specific_values = nil)
            (specific_values || values).map { |v| [human_name_for(v), v] }
          end

          class_eval <<-RUBY, __FILE__, __LINE__ + 1
            # def self.human_name_for(name)
            #   ::I18n.t(name, scope: "enums.test_model", default: name)
            # end

            def self.human_name_for(name)
              ::I18n.t(name, scope: "enums.#{i18n_scope}", default: name)
            end
          RUBY
        end

        enum_values.each do |enum_value|
          const_set Inflector.underscore(enum_value).upcase, value_class.new(enum_value).freeze
        end

        aliases.each_key do |key|
          class_eval <<-RUBY, __FILE__, __LINE__ + 1
            # def self.forming
            #   @alias_forming ||= machine.fetch_alias('forming').freeze
            # end

            def self.#{key}
              @alias_#{key} ||= machine.fetch_alias('#{key}').freeze
            end
          RUBY
        end

        private_class_method def self.const_missing(name)
          name_s = name.to_s
          return super unless name_s.include?("__")

          const_set name_s, name_s.split("__").map { |i| const_get(i) }.freeze
        end
      end
    end

    def self.build_enum_decorator(enum_class, attr)
      enum_const_name = attr.to_s.upcase

      define_methods = Module.new
      define_methods.class_eval <<-RUBY, __FILE__, __LINE__ + 1
        # def state
        #   enum_value = super()
        #   return unless enum_value
        #
        #   return @__enum_value_state if @__enum_value_state == enum_value
        #
        #   @__enum_value_state = self.class::STATE.value_attribute_mapping.fetch(enum_value).dup
        #   @__enum_value_state.record = self
        #   @__enum_value_state.freeze
        # end
        #
        # def initialize_dup(other)
        #   @__enum_value_state = nil
        #   super
        # end
        #
        # def initialize_clone(other, ...)
        #   @__enum_value_state = nil
        #   super
        # end

        def #{attr}
          enum_value = super()
          return unless enum_value

          return @__enum_value_#{attr} if @__enum_value_#{attr} == enum_value

          @__enum_value_#{attr} = self.class::#{enum_const_name}.value_attribute_mapping.fetch(enum_value).dup
          @__enum_value_#{attr}.record = self
          @__enum_value_#{attr}.freeze
        end

        def initialize_dup(other)
          @__enum_value_#{attr} = nil
          super
        end

        def initialize_clone(other, ...)
          @__enum_value_#{attr} = nil
          super
        end
      RUBY

      Module.new do
        define_singleton_method(:included) do |decorating_class|
          decorating_class.prepend define_methods
          decorating_class.const_set enum_const_name, enum_class
        end
      end
    end
  end
end
