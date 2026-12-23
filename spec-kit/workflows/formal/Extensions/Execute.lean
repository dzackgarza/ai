import Extension

namespace OpenMath.Extensions.Execute
open Extension

def program : Extension.Program := {
  id := "mr-execute",
  name := "Execute one role",
  version := "0.1.1",
  description := "Inspect the actual same-packet return after execution, preserve complete surviving evidence, and allow one bounded process or representation repair before the parent freezes it.",
  inputs := Runtime.inputs,
  steps := [
    .shell "bind" {
      run := Runtime.decision,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_RESULT_JSON", "[]")
      ]
    },
    .command "primary" {
      command := "speckit.mathematical-research.work",
      integration := "{{ inputs.integration }}",
      capture := true,
      timeout := 14400,
      continueOnError := true,
      input := [
        ("args", "{{ steps.bind.output.data.input.agent_args | to_json }}")
      ]
    },
    .shell "primary-inspect" {
      run := Runtime.inspect,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ steps.bind.output.data.input.agent_args.scope_id }}"),
        ("MR_STAGE", "{{ steps.bind.output.data.input.agent_args.stage }}"),
        ("MR_PACKET_PATH", "{{ steps.bind.output.data.input.agent_args.packet_path }}")
      ]
    },
    .branch "retry-incomplete-return" "{{ not steps.primary-inspect.output.data.valid and steps.primary-inspect.output.data.retryable }}" [
      .command "retry" {
        command := "speckit.mathematical-research.work",
        integration := "{{ inputs.integration }}",
        capture := true,
        timeout := 14400,
        continueOnError := true,
        input := [
          ("args", "{{ steps.primary-inspect.output.data.recovery_args | to_json }}")
        ]
      },
      .shell "retry-inspect" {
        run := Runtime.inspect,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ steps.bind.output.data.input.agent_args.scope_id }}"),
          ("MR_STAGE", "{{ steps.bind.output.data.input.agent_args.stage }}"),
          ("MR_PACKET_PATH", "{{ steps.bind.output.data.input.agent_args.packet_path }}")
        ]
      }
    ] [],
    .shell "require-valid-return" {
      run := "test \"$MR_VALID\" = true",
      json := false,
      timeout := some 30,
      env := [
        ("MR_VALID", "{{ steps.retry-inspect.output.data.valid | default(steps.primary-inspect.output.data.valid) | to_json }}")
      ]
    }
  ],
  outputs := [
    ("execution-state", "{{ steps.require-valid-return.status }}")
  ]
}

end OpenMath.Extensions.Execute
