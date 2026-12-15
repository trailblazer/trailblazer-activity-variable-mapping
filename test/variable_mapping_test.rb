require "test_helper"

class VariableMappingTest < Minitest::Spec
  it "provides {VariableMapping.nodes} as a frontend to the DSL. internal use, only!" do
    my_step = ->(lib_ctx, flow_options, signal, target_ctx:, **) do
      target_ctx = target_ctx.merge(
        bogus: true,
        model: target_ctx.keys
      )

      return lib_ctx, flow_options, signal
    end

    in_node, out_node = Trailblazer::Activity::VariableMapping.nodes(
      exec_context: self,
      Trailblazer::Activity::VariableMapping::DSL.Out() => [:model]
    )

    my_circuit = Trailblazer::Circuit::Builder.Circuit(
      [:in, node: in_node],
      [:my_step, my_step],
      [:out, node: out_node]
    )

    assert_run my_circuit, target_ctx: {params: 1, more: 2},
      seq: nil,
      expected_ctx_variables: {params: 1, more: 2, model: [:params, :more]}
  end
end
