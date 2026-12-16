require "test_helper"

# Test the normalizer
# DISCUSS: these are unit tests.
class DslTest < Minitest::Spec
  it "what" do
    lib_ctx, flow_options, signal = assert_run node: Trailblazer::Activity::VariableMapping::DSL::Normalizer::Node,
      Trailblazer::Activity::VariableMapping::DSL::Inject() => [:http],
      Trailblazer::Activity::VariableMapping::DSL.Out() => ->(ctx, slug:, **) { {my_slug: slug} },
      adds_for_task_wrap: [], # this is part of the DSL specification/convention/whatever.
      exec_context: self,

      seq: [],
      terminus: Trailblazer::Activity::Right

    assert_equal lib_ctx[:adds_for_task_wrap].size, 2
    assert_equal lib_ctx[:adds_for_task_wrap][0][2..3], [:before, :"task_wrap.call_task"]
    assert_equal lib_ctx[:adds_for_task_wrap][1][2..3], [:after, :"task_wrap.call_task"]
  end

  it "creates empty pipes when no filters wanted" do
    lib_ctx, flow_options, signal = assert_run node: Trailblazer::Activity::VariableMapping::DSL::Normalizer::Node,
      adds_for_task_wrap: [], # this is part of the DSL specification/convention/whatever.

      seq: [],
      terminus: Trailblazer::Activity::Left

    assert_equal lib_ctx[:adds_for_task_wrap], []
    assert_equal flow_options.to_h, {}
    # assert_equal signal, Trailblazer::Activity::Left
  end
end

class DslIntegrationTest < Minitest::Spec
  let(:dsl) { Trailblazer::Activity::VariableMapping::DSL }

  describe "#Inject" do
    let(:options) { {dsl.Inject() => [:http]} }

    it "with empty ctx, nothing gets injected" do
      assert_dsl **options, expected: {captured: ["{}", "{}"]}
    end

    it "with variables in ctx, those are visible" do
      assert_dsl **options, expected: {random: 1, captured: [{:random=>1}.inspect, {:random=>1}.inspect]}, target_ctx: {random: 1}
    end

    it "with variables in ctx + inject variable, all are visible" do
      assert_dsl **options, expected: {captured: [{:random=>1, :http=>2}.inspect, {:random=>1, :http=>2}.inspect]}, target_ctx: {random: 1, http: 2}
    end

    it "injected variable can be {nil}" do
      assert_dsl **options, expected: {captured: [{:random=>1, :http=>nil}.inspect, {:random=>1, :http=>nil}.inspect]}, target_ctx: {random: 1, http: nil}
    end

    it "we can have multiple Inject with one configured variable" do
      options = {
        **self.options,
        dsl.Inject() => [:db],
        dsl.Inject() => [:logger],
      }

      assert_dsl **options,
        expected: {captured: [{:random=>1, :http=>2, :logger=>Object}.inspect, {:random=>1, :http=>2, :logger=>Object}.inspect]}, target_ctx: {random: 1, http: 2, logger: Object}

      # test that :db is also injected.
      assert_dsl **options,
        expected: {captured: [{:random=>1, :db=>Object}.inspect, {:random=>1, :db=>Object}.inspect]}, target_ctx: {random: 1, db: Object}
    end

    it "we can also configure multiple variables" do
      options = {
        **self.options,
        dsl.Inject() => [:db, :logger]
      }

      assert_dsl **options,
        expected: {captured: [{:random=>1, :http=>2, :logger=>Object}.inspect, {:random=>1, :http=>2, :logger=>Object}.inspect]}, target_ctx: {random: 1, http: 2, logger: Object}

      # test that :db is also injected.
      assert_dsl **options,
        expected: {captured: [{:random=>1, :db=>Object}.inspect, {:random=>1, :db=>Object}.inspect]}, target_ctx: {random: 1, db: Object}
    end

    it "without Out(), {pollute} is visible outside" do
      assert_dsl **options,
        expected: {
          captured: [{:pollute=>true}.inspect, "{}"],
          pollute: 1 # outside, we see the pollution.
        },
        target_ctx: {pollute: true}
    end

    it "without Out() + inject variable, {pollute} is visible outside" do
      assert_dsl **options,
        expected: {
          captured: [{:pollute=>true, :http=>Object}.inspect, {:http=>Object}.inspect],
          pollute: 1 # outside, we see the pollution.
        },
        target_ctx: {pollute: true, http: Object}
    end

    it "with Out() => [], all private variables are discarded" do
      options = {
        **self.options,
        dsl.Out() => []
      }

      assert_dsl **options,
        expected: {}, target_ctx: {pollute: true}
    end

    it "with Out() => [], injected variables are discarded, too!" do
      options = {
        **self.options,
        dsl.Out() => []
      }

      assert_dsl **options,
        expected: {}, target_ctx: {pollute: true, http: Object}
    end

    it "injected variables can be exposed" do
      options = {
        **self.options,
        dsl.Out() => [:http]
      }

      assert_dsl **options,
        expected: {http: Object}, target_ctx: {pollute: true, http: Object}

      # However, they're always exposed, no Conditional, yet. We'd need Outject().
      assert_dsl **options,
        expected: {http: nil}, target_ctx: {pollute: true}
    end
  end


  describe "Inject => ->(*) { snippet }" do
    let(:options) do
      options = {
        dsl.Inject(:http) => ->(ctx, **kws) { [ctx.inspect, kws.inspect] }
      }
    end

    it "if variable is absent, it defaults. the block can see the {ctx} + kws" do
      assert_dsl **options,
        expected: {
          captured: [ctx = {:params=>{}, :http=>[{:params=>{}}.inspect, {:params=>{}}.inspect]}.inspect, ctx] # {:http} is defaulted.
        }, target_ctx: {params: {}}
    end

    it "if present, the defaulting is skipped" do
      assert_dsl **options,
        expected: {captured: [ctx = {:params=>{}, :http=>Object}.inspect, ctx]},
        target_ctx: {params: {}, http: Object}
    end
  end

  describe "Inject => {:instance_method}" do
    let(:options) do
      options = {
        dsl.Inject(:http) => :my_inject_defaulter
      }
    end

    def my_inject_defaulter(ctx, **kws)
      [ctx.inspect, kws.inspect]
    end

    it "if variable is absent, it defaults. the block can see the {ctx} + kws" do
      assert_dsl **options,
        exec_context: self,
        expected: {
          captured: [ctx = {:params=>{}, :http=>[{:params=>{}}.inspect, {:params=>{}}.inspect]}.inspect, ctx] # {:http} is defaulted.
        }, target_ctx: {params: {}}
    end

    it "if present, the defaulting is skipped" do
      assert_dsl **options,
        exec_context: self,
        expected: {captured: [ctx = {:params=>{}, :http=>Object}.inspect, ctx]},
        target_ctx: {params: {}, http: Object}
    end
  end

  describe "Inject(:variable, override: true) => :my_inject_defaulter" do
    let(:options) do
      options = {
        dsl.Inject(:http, override: true) => :my_inject_defaulter
      }
    end

    def my_inject_defaulter(ctx, **kws)
      [ctx.inspect, kws.inspect]
    end

    it "if variable is absent, it defaults. the block can see the {ctx} + kws" do
      what_filter_sees = [{:params=>{}}.inspect, {:params=>{}}.inspect]

      assert_dsl **options,
        exec_context: self,
        expected: {
          captured: [ctx = {:params=>{}, :http=>what_filter_sees}.inspect, ctx] # {:http} is defaulted.
        }, target_ctx: {params: {}}
    end

    it "if present, it is still defaulted as we're overriding" do
      # the override filter sees the "original" {:http} variable.
      what_filter_sees = [{:params=>{}, :http=>Object}.inspect, {:params=>{}, :http=>Object}.inspect]

      assert_dsl **options,
        exec_context: self,
        expected: {
          # the task sees what the override filter sees.
          captured: [ctx = {:params=>{}, :http=>what_filter_sees}.inspect, ctx] # {:http} is still defaulted.
        }, target_ctx: {params: {}, http: Object}
    end
  end

  describe "Inject(:variable, override: true) => ->(*) { snippet }" do
    let(:options) do
      options = {
        dsl.Inject(:http, override: true) => ->(ctx, **kws) { [ctx.inspect, kws.inspect] }
      }
    end

    it "if variable is absent, it defaults. the block can see the {ctx} + kws" do
      what_filter_sees = [{:params=>{}}.inspect, {:params=>{}}.inspect]

      assert_dsl **options,
        exec_context: self,
        expected: {
          captured: [ctx = {:params=>{}, :http=>what_filter_sees}.inspect, ctx] # {:http} is defaulted.
        }, target_ctx: {params: {}}
    end

    it "if present, it is still defaulted as we're overriding" do
      # the override filter sees the "original" {:http} variable.
      what_filter_sees = [{:params=>{}, :http=>Object}.inspect, {:params=>{}, :http=>Object}.inspect]

      assert_dsl **options,
        exec_context: self,
        expected: {
          # the task sees what the override filter sees.
          captured: [ctx = {:params=>{}, :http=>what_filter_sees}.inspect, ctx] # {:http} is still defaulted.
        }, target_ctx: {params: {}, http: Object}
    end
  end

  # DISCUSS: the idea of this block is to test "generic" behavior, unrelated to the type of In() and type of the provider
  describe "In()" do
    let(:options) { {dsl.In() => [:http]} }

    it "with empty ctx, :http will be set to {nil}" do
      assert_dsl **options, expected: {captured: [{:http=>nil}.inspect, {:http=>nil}.inspect]}
    end

    it "In() passes {:http}" do
      assert_dsl **options, expected: {captured: [{:http=>Object}.inspect, {:http=>Object}.inspect]},
        target_ctx: {http: Object}
    end

    it "In() variables don't bleed into the following step / the outside" do
      assert_dsl **options,
        expected: {captured: [{:http=>nil}.inspect, {:http=>nil}.inspect]}, # we don't see anything but {:captured} on the outside.
        target_ctx: {}
    end
  end

  describe "In() => ->{}" do
    it "In() => ->(*) { snippet } whitelists and doesn't pass other variables" do
      # raise "after that, implement Inject() :override"

      options = {
        dsl.In() => ->(ctx, **kws) { {a: [ctx.inspect, kws.inspect]} }
      }

      what_filter_a_sees = [{:from_outside=>1}.inspect, {:from_outside=>1}.inspect]

      assert_dsl **options,
        expected: {captured: [{:a=>what_filter_a_sees}.inspect, {:a=>what_filter_a_sees}.inspect]},
        target_ctx: {from_outside: 1}
    end
  end

  describe "In() => :instance_method" do
    it "In() => :instance_method whitelists and doesn't pass other variables" do
      options = {
        dsl.In() => :my_input,
      }

      def my_input(ctx, **kws)
        {a: [ctx.inspect, kws.inspect]}
      end

      what_filter_a_sees = [{:from_outside=>1}.inspect, {:from_outside=>1}.inspect]

      assert_dsl **options,
        expected: {captured: [{:a=>what_filter_a_sees}.inspect, {:a=>what_filter_a_sees}.inspect]},
        target_ctx: {from_outside: 1}
    end
  end

  describe "In() => {:model => :my_model}" do
    it "maps variable names" do
      options = {
        dsl.In() => {
          :params => :my_params,
          :current_user => :my_user
        },
      }

      assert_dsl **options,
        target_ctx: {from_outside: 1, params: {}},
        expected: {captured: [ctx = {:my_params=>{}, :my_user=>nil}.inspect, ctx]}
    end
  end

  describe "Out() => ->(*) { snippet }" do
    def my_output(ctx, **kws)
      {my_out: [ctx.class, ctx.to_h.inspect, kws.inspect]}
    end

    it "without In() or Inject(), we see all outside variables" do
      options = {
        dsl.Out() => method(:my_output),
      }

      what_step_sees = {:params=>{}, :model=>Object}.inspect

      assert_dsl **options,
        # exec_context: self,
        target_ctx: {params: {}, model: Object},
        expected: {
          :my_out=>[
            Trailblazer::Activity::VariableMapping::Context, # in the Out() filter, we see a Context instance from In().
            # the step sees all variabes from outside (:captured).
            ctx = {:params=>{}, :model=>Object, :captured=>[what_step_sees, what_step_sees]}.inspect,
            ctx
          ]
        }
    end

    it "Out() => :instance_method" do
      options = {
        dsl.Out() => :my_output,
      }

      what_step_sees = {:params=>{}, :model=>Object}.inspect

      assert_dsl **options,
        # exec_context: self,
        target_ctx: {params: {}, model: Object},
        expected: {
          :my_out=>[
            Trailblazer::Activity::VariableMapping::Context, # in the Out() filter, we see a Context instance from In().
            # the step sees all variabes from outside (:captured).
            ctx = {:params=>{}, :model=>Object, :captured=>[what_step_sees, what_step_sees]}.inspect,
            ctx
          ]
        }
    end

    it "Out() => [] to whitelist variables to expose" do
      options = {
        dsl.Out() => [:captured],
      }

      assert_dsl **options,
        target_ctx: {params: {}, pollute: true},
        expected: {
          # we only see {:captured}
          :captured=>[
            {:params=>{}, :pollute=>true}.inspect,
            {:params=>{}}.inspect
          ]
        }

      # TODO: move this somewhere?
      # let's cross-test if {:pollute} is actually written to ctx.
      assert_dsl dsl.Out() => [:pollute],
        target_ctx: {params: {}, pollute: true},
        expected: {
          # we only see {:pollute}
          :pollute=>1
        }
    end

    it "Out() => {} for mapping" do
      options = {
        dsl.Out() => {:captured => :my_captured},
      }

      assert_dsl **options,
        target_ctx: {params: {}, pollute: true},
        expected: {
          # we only see {:my_captured}
          :my_captured=>[
            {:params=>{}, :pollute=>true}.inspect,
            {:params=>{}}.inspect
          ]
        }
    end

    it "Out(:pass_outer_ctx) => ->(*) { snippet }" do
      options = {
        dsl.Out(pass_outer_ctx: true) => ->(ctx, outer_ctx:, **kws) {
          {
            my_captured: [ctx.class, ctx.to_h.inspect, outer_ctx.inspect, kws.inspect]
          }
        }
      }

      assert_dsl **options,
        target_ctx: {model: Object},
        expected: {
          # we only see {:my_captured}
          :my_captured=>[
            Trailblazer::Activity::VariableMapping::Context,
            {:model=>Object, :captured=>[{:model=>Object}.inspect, {:model=>Object}.inspect], :outer_ctx=>{:model=>Object}}.inspect,
            {:model=>Object}.inspect, # outer_ctx
            {:model=>Object, :captured=>[{:model=>Object}.inspect, {:model=>Object}.inspect]}.inspect
          ]
        }
    end

    it "we can expose variables that don't exist" do
      options = {
        dsl.Out() => [:i_dont_exist]
      }

      assert_dsl **options,
        target_ctx: {params: {}, pollute: true},
        expected: {
          # variable is {nil}.
          :i_dont_exist=>nil
        }
    end

    it "we can expose nothing, discarding all variables" do
      options = {
        dsl.Out() => []
      }

      assert_dsl **options,
        target_ctx: {params: {}, pollute: true},
        expected: {}
    end

    it "we can expose Inject() variables" do
      options = {
        dsl.Inject(:slug) => ->(*) { "snippet" },
        dsl.Out() => [:slug]
      }

      assert_dsl **options,
        target_ctx: {params: {}, pollute: true},
        expected: {slug: "snippet"}
    end

    it "we can expose In() variables" do
      options = {
        dsl.In() => ->(*) { {slug: "snippet"} },
        dsl.Out() => [:slug]
      }

      assert_dsl **options,
        target_ctx: {params: {}, pollute: true},
        expected: {slug: "snippet"}
    end
  end

  # Idea here: test generic behavior of ordering etc, properties of the pipeline character.
  describe "#what" do
    it "two In(), the latter one wins" do
      options = {
        dsl.In() => ->(*) { {a: 1} },
        dsl.In() => ->(*) { {a: 2} },
      }

      assert_dsl **options, expected: {captured: [{:a=>2}.inspect, {:a=>2}.inspect]}
    end

    it "two Inject(), the latter one wins" do
      options = {
        dsl.Inject(:a) => ->(*) { 1 },
        dsl.Inject(:a) => ->(*) { 2 },
      }

      assert_dsl **options, expected: {captured: [{:a=>2}.inspect, {:a=>2}.inspect]}
    end

    it "two Out(), the latter one wins" do
      options = {
        dsl.Out() => ->(*) { {a: 1} },
        dsl.Out() => ->(*) { {a: 2} },
      }

      assert_dsl **options, expected: {a: 2}
    end

    it "compound test" do
      options = {
        dsl.In() => [:params, :current_user],
        dsl.Inject() => [:http],
        dsl.Out() => [:captured]
      }

      assert_dsl **options,
        target_ctx: {current_user: Object, params: {}},
        expected: {captured: [ctx = {:params=>{}, :current_user=>Object}.inspect, ctx]}

      assert_dsl **options,
        target_ctx: {current_user: Object, params: {}, http: Module},
        expected: {captured: [ctx = {:http=>Module, :params=>{}, :current_user=>Object}.inspect, ctx]}
    end

  #   let(:my_provider) do
  #   ->(lib_ctx, flow_options, signal, index:, **) do
  #     return lib_ctx, flow_options, index
  #   end
  # end

  # it "allows building a custom filter with lib interface" do
  #   # Inject(custom: true) => {args_for_step_build: [my_provider, adapters: ADAPTERS_FOR_LIB], write_name: :index, wrap: true]}

  #   my_node = Trailblazer::Activity::VariableMapping::Runtime::Filter.build(
  #     args_for_step_build: [my_provider, adapters: Trailblazer::Activity::Step::ADAPTERS_FOR_LIB],
  #     write_name: :index,
  #     wrap: true
  #   )

  #   assert_run node: my_node, seq: [], index: 1, aggregate: {}, terminus: {index: 1}
  # end
    it "custom filter builder" do
      my_custom_filter_builder = Class.new(Trailblazer::Activity::VariableMapping::DSL::Inject) do
        def call(*)
          my_provider = ->(lib_ctx, flow_options, signal, index:, **) do
            return lib_ctx, flow_options, index
          end

          my_node = Trailblazer::Activity::VariableMapping::Runtime::Filter.build(
            args_for_step_build: [my_provider, adapters: Trailblazer::Activity::Step::ADAPTERS_FOR_LIB],
            write_name: :index,
            wrap: true
          )

          [[:my_filter, node: my_node]]
        end
      end.new

      options = {
        my_custom_filter_builder => nil,
      }

      lib_ctx, _ = build_adds_from_dsl(options) # build the actual taskWrap steps.
      my_task_wrap = mock_task_wrap_circuit(**lib_ctx)

      lib_ctx, _ = assert_run my_task_wrap,
        seq: [],
        # target_ctx: {},
        index: 1,
        terminus: Trailblazer::Activity::Right

      assert_equal lib_ctx, {index: 1, :target_ctx=>{:seq=>[], :captured=>["{:seq=>[], :index=>1}", "{:seq=>[], :index=>1}"]}}
    end

    it "custom filter via {custom: true}" do
      my_custom_filter_builder = Class.new(Trailblazer::Activity::VariableMapping::DSL::Inject) do
        def call(*)
          my_provider = ->(lib_ctx, flow_options, signal, index:, **) do
            return lib_ctx, flow_options, index
          end

          my_node = Trailblazer::Activity::VariableMapping::Runtime::Filter.build(
            args_for_step_build: [my_provider, adapters: Trailblazer::Activity::Step::ADAPTERS_FOR_LIB],
            write_name: :index,
            wrap: true
          )

          [[:my_filter, node: my_node]]
        end
      end.new

      options = {
        my_custom_filter_builder => nil,
      }

      lib_ctx, _ = build_adds_from_dsl(options) # build the actual taskWrap steps.
      my_task_wrap = mock_task_wrap_circuit(**lib_ctx)

      lib_ctx, _ = assert_run my_task_wrap,
        seq: [],
        # target_ctx: {},
        index: 1,
        terminus: Trailblazer::Activity::Right

      assert_equal lib_ctx, {index: 1, :target_ctx=>{:seq=>[], :captured=>[{:seq=>[], :index=>1}.inspect, {:seq=>[], :index=>1}.inspect]}}
    end
  end


  def my_capture_step(ctx, pollute: false, **kws)
    ctx[:captured] = [ctx.to_h.inspect, kws.inspect]

    ctx[:pollute] = 1 if pollute
    true
  end

  def mock_task_wrap_circuit(adds_for_task_wrap:, call_task: method(:my_capture_step), **)
    call_task_step = Trailblazer::Activity::Step.build(call_task)

    my_task_wrap = Trailblazer::Circuit::Builder.Pipeline(
      [:"task_wrap.call_task", node: call_task_step],
    )

    Trailblazer::Circuit::Adds.(my_task_wrap, *adds_for_task_wrap)
  end

  # DISCUSS: admittedly, building a "fake normalizer" here is a bit cryptic.
  def build_adds_from_dsl(vm_options)
    Trailblazer::Activity::VariableMapping::DSL::Normalizer::Node.(
      vm_options.merge(
        exec_context: self,
        adds_for_task_wrap: []
      ),
      Trailblazer::Circuit::Node::Runner.new,
      nil
    )
  end

  def assert_dsl(target_ctx: {}, expected:, **options)
    lib_ctx, _ = build_adds_from_dsl(options) # build the actual taskWrap steps.
    my_task_wrap = mock_task_wrap_circuit(**lib_ctx)

    lib_ctx, _ = assert_run my_task_wrap,
      seq: nil,
      target_ctx: target_ctx,
      # original_target_ctx:  {params: {}},
      terminus: Trailblazer::Activity::Right

    expected = target_ctx.merge(expected)

    assert_equal lib_ctx[:target_ctx], expected
  end
end
