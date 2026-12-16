module Trailblazer
  class Activity
    module VariableMapping
      module DSL
        module Blueprint # Blueprint meaning "an array of rows (each row containing a Runtime::Filter instance) that can go into a Pipeline builder!"
          # A Builder creates a blueprint (several filter nodes).
          class Builder # implements In() and most Out().
            def self.call(right_options, **left_options)
              if right_options.is_a?(Array)
                right_options = right_options.collect { |read_name| [read_name, read_name] }.to_h
              end

              if right_options.is_a?(Hash)
                filter_nodes = right_options.collect do |read_name, write_name|
                  build_row_for_mapping(read_name: read_name, write_name: write_name)
                end

                return filter_nodes
              end
              # right-hand is a provider: ->(*) { ... }
              build_rows(right_options, **left_options)
            end

            def self.build_rows(right_options, **options)
              [
                build_row(right_options, **options)
              ] # @options is usually {read_name: :slug}
            end

            def self.build_row(provider, id: :"in.#{provider}", exec_context_for_provider:, filter: Runtime::Filter, **options) # we don't need {write_name} etc here.
              [
                id,
                node: filter.build( # that's {Runtime::Filter.build}.
                  args_for_step_build: [provider, {exec_context: exec_context_for_provider}],
                  **options # FIXME: what is this exactly? always :read_name and :write_name?
                ),
              ]
            end

            # TODO: make [:model, :params] one fast filter.
            # implement one mapping a la {:model => :model}.
            def self.build_row_for_mapping(read_name:, write_name:, id: :"in.#{read_name} > #{write_name}")
              node = Runtime::Filter.build(
                id:                 id,
                args_for_step_build:  [:read_variable_from_target_ctx, {dynamic_exec_context: true}],
                read_name:          read_name,
                write_name:         write_name,
                wrap: true
              )

              [id, node: node] # for Pipeline().
            end

            class Inject < Builder
              def self.build_row(provider_for_default, read_name:, write_name: read_name, id: :"inject.#{provider_for_default}", exec_context_for_provider:)
                inject_node = Runtime::Filter::Defaulted.build(
                  id:                   id,
                  read_name:            read_name,
                  write_name:           write_name,
                  args_for_default_provider: [
                    provider_for_default,
                    exec_context: exec_context_for_provider # DISCUSS: hm, we don't need this for callables, only :instance_method.
                  ],
                )

                return id, {node: inject_node}
              end

              def self.build_row_for_mapping(read_name:, write_name:, id: :"inject.#{read_name} > #{write_name}")
                node = Runtime::Filter::Conditioned.build(
                  id:                 id,
                  read_name:          read_name,
                  write_name:         write_name,
                )

                return id, {node: node}
              end
            end
          end
        end # Blueprint
      end
    end
  end
end
