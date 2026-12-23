# frozen_string_literal: true

module EnumMachine
  module DriverActiveRecord
    def enum_machine(attr, enum_values, i18n_scope: nil, value_decorator: nil, &block)
      klass = self

      i18n_scope ||= "#{klass.base_class.to_s.underscore}.#{attr}"

      enum_const_name = attr.to_s.upcase
      machine = Machine.new(enum_values, klass, enum_const_name, attr)
      machine.instance_eval(&block) if block

      value_class = BuildValueClass.call(enum_values: enum_values, i18n_scope: i18n_scope, machine: machine, value_decorator: value_decorator)
      enum_class = BuildEnumClass.call(
        enum_values:       enum_values,
        i18n_scope:        i18n_scope,
        machine:           machine,
        value_class:       value_class,
        strict_enum_value: false,
      )

      value_class.extend(AttributePersistenceMethods[attr, enum_values])

      if machine.transitions?
        forced_value_module = Module.new
        forced_value_module.class_eval <<-RUBY, __FILE__, __LINE__ + 1
          # def state
          #   @__enum_machine_state_forced_value || super()
          # end

          def #{attr}
            @__enum_machine_#{attr}_forced_value || super()
          end
        RUBY
        klass.prepend(forced_value_module)

        klass.class_eval <<-RUBY, __FILE__, __LINE__ + 1 # rubocop:disable Style/DocumentDynamicEvalDefinition
          before_save :__enum_machine_#{attr}_before_save
          after_save :__enum_machine_#{attr}_after_save

          def __enum_machine_#{attr}_before_save
            if (attr_changes = changes['#{attr}']) && !@__enum_machine_#{attr}_skip_transitions
              value_was, value_new = *attr_changes
              self.class::#{enum_const_name}.machine.fetch_before_transitions(attr_changes).each do |block|
                @__enum_machine_#{attr}_forced_value = value_was
                instance_exec(self, value_was, value_new, &block)
              ensure
                @__enum_machine_#{attr}_forced_value = nil
              end
            end
          end

          def __enum_machine_#{attr}_after_save
            if (attr_changes = previous_changes['#{attr}']) && !@__enum_machine_#{attr}_skip_transitions
              self.class::#{enum_const_name}.machine.fetch_after_transitions(attr_changes).each { |block| instance_exec(self, *attr_changes, &block) }
            end
          end
        RUBY
      end

      define_methods = BuildEnumDecorator.call(attr, strict_enum_value: false)
      define_methods.class_eval <<-RUBY, __FILE__, __LINE__ + 1
        # def skip_state_transitions
        #   @__enum_machine_state_skip_transitions = true
        #   yield
        # ensure
        #   @__enum_machine_state_skip_transitions = false
        # end

        def skip_#{attr}_transitions
          @__enum_machine_#{attr}_skip_transitions = true
          yield
        ensure
          @__enum_machine_#{attr}_skip_transitions = false
        end
      RUBY

      klass.prepend(define_methods)
      klass.const_set(enum_const_name, enum_class)
    end
  end
end
