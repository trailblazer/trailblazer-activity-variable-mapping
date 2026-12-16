module Trailblazer
  class Activity
    module VariableMapping
      # Code invoked through the normalizer, building runtime structures.
      # Naming
      #   Option: Tuple => user filter
      #   Tuple: #<In ...>
      module DSL

        module Input
          module_function

          # NOTE: this is sitting in DSL because we're processing Tuples here, which is a DSL concept (?).
          def convert_tuples_to_node(tuples, add_default_ctx:, build_class: Build::Input, exec_context_for_provider:) # at this point, we already know if there are In(), or only Inject().
            # produce an array of [id, #<Filter>] "rows", they make up the input/output pipe.
            filters_blueprint = tuples.flat_map do |left_tuple, right_option|
              builder, left_options = left_tuple.to_a

              # Build the actual Filter instance.
              builder.(
                right_option, # sometimes this is [:model], sometimes it's a callable, etc.
                exec_context_for_provider: exec_context_for_provider, # this is usually the operation instance, the exec_context for :instance_method providers by the user. DISCUSS: we set that per filter pipe?
                **left_options,
              )
            end

            # Create a Pipeline with the filter ary above and some additional behavior (eg merging outer ctx).
            build_class.(filters_blueprint, add_default_ctx: add_default_ctx) # returns node
          end
        end

        module Output
          extend Input

          module_function

          def convert_tuples_to_node(tuples, build_class: Build::Output, **)
            super # DISCUSS: use inheritance or delegation or module?
          end
        end

        # Keeps user's DSL configuration for a particular io-pipe step.
        # Implements the interface for the actual I/O code and is DSL code happening in the normalizer.
        # The actual I/O code expects {DSL::In} and {DSL::Out} objects to generate the two io-pipes.
        #
        # If a user needs to inject their own private iop step they can create this data structure with desired values here.
        # This is also the reason why a lot of options computation such as {:with_outer_ctx} happens here and not in the IO code.

        class Tuple
          def initialize(builder, **options)
            @builder = builder
            @options = options
          end

          def to_a = [@builder, @options]
        end

        # In, Out and Inject are objects instantiated when using the DSL, for instance {In() => [:model]}.
        #
        #
        #    also, the sooner we complain about a missing or wrong kwarg, the better. Maybe In() should already verify options?
        class In < Tuple
        end

        class Out < Tuple
        end

        # This class is supposed to hold configuration options for Inject().
        #
        # Inject can be 1. "with condition": only add to aggregate if variable is present in original_ctx.
        #               2. "with condition" and default.
        #               3. override: like 2. with a condition always {false}.
        class Inject < Tuple
        end # Inject

        def self.In(variable_name = nil, tuple_class: In, builder: Blueprint::Builder, **left_options)
          tuple_class.new(
            builder,
            read_name: variable_name, # DISCUSS: we're storing the variable_name here, in In() we never have one.
            write_name: variable_name, # FIXME: we don't always want that.
            **left_options,
          )
        end

        # Builder for a DSL Output() object.
        def self.Out(variable_name = nil, pass_outer_ctx: false, tuple_class: Out, **left_options)
          # tuple_class = Out::PassOuterCtx if pass_outer_ctx # DISCUSS: how would this work with multiple features activated?
          return In(variable_name, tuple_class: tuple_class, **left_options, filter: Runtime::Filter::Out::PassOuterCtx) if pass_outer_ctx # DISCUSS: how would this work with multiple features activated?

          In(variable_name, tuple_class: tuple_class, **left_options)
        end

        # Used in the DSL by you.
        def self.Inject(variable_name = nil, override: nil, tuple_class: Inject, builder: Blueprint::Builder::Inject, **left_options)
          # builder = Inject::Override if override
          return In(variable_name, tuple_class: tuple_class, **left_options, filter: Runtime::Filter::Override) if override # use In's builder!

          In(variable_name, tuple_class: tuple_class, builder: builder, **left_options)
        end
      end
    end
  end
end
