require "trailblazer/activity"

module Trailblazer
  class Activity
    module VariableMapping
    end
  end
end

require "trailblazer/activity/variable_mapping/build/input"
require "trailblazer/activity/variable_mapping/build/output" # DISCUSS: separate file?
require "trailblazer/activity/variable_mapping/dsl"
require "trailblazer/activity/variable_mapping/dsl/blueprint"
require "trailblazer/activity/variable_mapping/dsl/normalizer"
require "trailblazer/activity/variable_mapping/runtime"
require "trailblazer/activity/variable_mapping/runtime/filter"
require "trailblazer/activity/variable_mapping/context"
require "trailblazer/activity/variable_mapping/dsl/helper"


module Trailblazer
  class Activity
    module VariableMapping
      TOPOLOGY_BUILD_OPTIONS = {
        helpers: {
          DSL::Helper => [:In, :Out, :Inject]
        },
        adds: [
          [
            :variable_mapping, DSL::Normalizer::Node,
            :before, :normalize_wirings
          ],
        ],
      }

      # DISCUSS: this represents the mini DSL we need for Each and probably in many other gems like Represenable, too.
      def self.nodes(**dsl_options) # required: {:exec_context}!
        normalizer_circuit = DSL::Normalizer::Node.task
        normalizer_circuit = Circuit::Adds.(normalizer_circuit, [nil, nil, :delete, :add_task_wrap_extensions]) # DISCUSS: alternative, provide a circuit without the last tw step.

        normalizer_node = Circuit::Node[normalizer_circuit, Circuit::Processor]
        lib_ctx, _ = normalizer_node.(dsl_options, Circuit::Node::Runner.new, nil)

        return lib_ctx[:node_for_input], lib_ctx[:node_for_output]
      end
    end
  end
end
