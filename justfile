set fallback := true

ai_review_ci_schema_version := "1"
ai_review_ci_profile := "docs-and-configs"
ai_review_ci_ref := "main"
ai_review_ci_release_channel := "main"
ai_review_ci_workflow_template_version := "1"
ai_review_ci_local_delegation := "global-justfile"
ai_review_ci_default_branch := "main"
set script-interpreter := ['uv', 'run', '--script']
qc-type := "python"


repo := env_var_or_default("REPO", env_var("HOME") / "ai")
home := env_var("HOME")


opencode_dir := repo / "opencode"
dotfiles_dir := repo / "dotfiles"


agents_md := repo / "AGENTS.global.md"
skills_dir := opencode_dir / "skills"
skill_cli_dir := opencode_dir / "scripts" / "skill"
skill_config_dir := home / ".config" / "skill"
skill_config := skill_config_dir / "config.toml"


specify_cli_release := "f884588212cbc68d8b2674e710d6a366b735e8e2"


tmux_conf := dotfiles_dir / "tmux.conf"
tmux_powerline_config := dotfiles_dir / "tmux-powerline" / "config.sh"
tmux_powerline_theme := dotfiles_dir / "tmux-powerline" / "themes" / "my-theme.sh"
tmux_restore_agents_dir := dotfiles_dir / "tmux-restore" / "agents"
tmux_systemd_dir := dotfiles_dir / "systemd"
openmath_host := "racknerd-dd7c4e1"
graphql_core := "graphql-core>=3.2.6,<3.3"
tmux_bin_dir := dotfiles_dir / "bin"


claude_home := home / ".claude"
codex_home := home / ".codex"
gemini_home := home / ".gemini"
qoder_home := home / ".qoder"
opencode_home := home / ".config/opencode"
kilo_home := home / ".config/kilo"
agents_home := home / ".agents"
kilocode_home := home / ".kilocode"
opencode_root := home / ".opencode"


[private]
default:
    @just --list

[doc("Exercise the installed tmux restore hook with pinned, ambiguous and archived OpenCode sessions.")]
test-tmux-opencode-restore:
    @timeout --signal=TERM --kill-after=5s 60s python3 "{{ justfile_directory() }}/opencode/scripts/tests/test_tmux_opencode_restore.py"

[doc("Exercise quota and rate-limit recovery through the native OpenCode session API.")]
test-fallback-runtime:
    @timeout --signal=TERM --kill-after=5s 60s python3 "{{ justfile_directory() }}/opencode/scripts/tests/test_rate_limit_fallback_runtime.py" RateLimitFallbackRuntimeTest.test_recovered_session_uses_ordered_whitelist

[doc("Exercise one OpenCode installation-layout case.")]
test-opencode-install-layout case="OpenCodeInstallLayoutTest.test_ensemble_state_moves_to_local_state":
    @timeout --signal=TERM --kill-after=5s 60s python3 "{{ justfile_directory() }}/opencode/scripts/tests/test_rate_limit_fallback.py" {{ case }}

[doc("Verify credential delivery on native OpenCode background service auto-start.")]
test-opencode-service-credentials:
    @timeout --signal=TERM --kill-after=5s 60s python3 "{{ justfile_directory() }}/opencode/scripts/tests/test_opencode_service_startup.py"

[doc("Check that the combined multi-source literature search output reports each source with its state and error.")]
test-lit-search:
    @timeout --signal=TERM --kill-after=5s 60s uv run --with requests python "{{ justfile_directory() }}/opencode/scripts/tests/test_lit_search.py"

[doc("Validate repository Markdown entrypoints and installed-skill WikiLinks.")]
[private]
test:
    @just --justfile {{ justfile() }} check-markdown README.md AGENTS.md AGENTS.global.md
    @just --justfile {{ justfile() }} check-skill-wikilinks
    @just --justfile {{ justfile() }} check-skill-frontmatter
    @just --justfile {{ justfile() }} _test-skill-cli
    @python3 "{{ justfile_directory() }}/opencode/scripts/tests/test_rate_limit_fallback.py"

[private]
_test-skill-cli:
    @uv run --project {{ skill_cli_dir }} --with pytest pytest -q {{ skill_cli_dir }}/tests/test_cli.py

[doc("Check the staged unit and prepare a stale workflow release for review.")]
[private]
test-commit: check-plan-task-dirs check-workflow-release test-native-unit-acceptance
    @ai-review-ci local-check --scope staged

[doc("Refuse a staged Lean workflow source that the staged release record does not hold.")]
[private]
check-workflow-release:
    @python3 "{{ justfile_directory() }}/scripts/check_workflow_release.py" --prepare

[private]
test-native-unit-acceptance:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "${SPECKIT_GIT_STEP:-}" == "git-commit-execute" ]] || exit 0
    message_file="${SPECKIT_COMMIT_MESSAGE_FILE:-}"
    [[ "$message_file" == /* && -f "$message_file" ]] || {
        printf 'Native execution has no valid commit message file\n' >&2; exit 1;
    }
    [[ "${SPECKIT_GIT_RUN:-}" =~ ^[a-f0-9-]+$ ]] || {
        printf 'Native execution has no valid run identity\n' >&2; exit 1;
    }
    binding=".specify/workflows/runs/$SPECKIT_GIT_RUN/binding.json"
    tasks=$(sed -n 's/^Spec-Kit-Tasks: //p' "$message_file")
    if [[ -z "$tasks" && ! -f "$binding" ]]; then
        state=".specify/workflows/runs/$SPECKIT_GIT_RUN/state.json"
        if [[ -f "$state" ]]; then
            owner=$(jq -r '.inputs.work_unit' "$state")
            if [[ "$owner" == "dzackgarza/ai#128" ]]; then
                just _accept-shared-host-repair
            fi
        fi
        exit 0
    fi
    [[ -n "$tasks" ]] || {
        printf 'Bound execution has no Spec-Kit-Tasks trailer\n' >&2; exit 1;
    }
    [[ -f "$binding" ]] || { printf 'Missing native bound unit\n' >&2; exit 1; }
    expected=$(jq -er '.tasks | join(", ")' "$binding")
    [[ "$tasks" == "$expected" ]] || {
        printf 'Commit task trailer differs from bound unit\n' >&2; exit 1;
    }
    [[ $(sed -n 's/^Spec-Kit-Run: //p' "$message_file") == "$SPECKIT_GIT_RUN" ]] || {
        printf 'Commit run trailer differs from native run\n' >&2; exit 1;
    }
    step=$(sed -n 's/^Spec-Kit-Step: //p' "$message_file")
    [[ "$step" == "$SPECKIT_GIT_STEP" || "$step" == *":$SPECKIT_GIT_STEP" ]] || {
        printf 'Commit step trailer differs from native execution\n' >&2; exit 1;
    }
    acceptance=$(sed -n 's/^Spec-Kit-Acceptance: //p' "$message_file")
    if [[ -n "$acceptance" ]]; then
        case "$acceptance" in
            shared-host-repair) just _accept-shared-host-repair ;;
            *) printf 'Unknown fixed acceptance %s\n' "$acceptance" >&2; exit 1 ;;
        esac
        exit 0
    fi
    feature=$(jq -er '.feature' "$binding")
    if [[ "$feature" == "specs/000-feedback-loop" ]]; then
        case "$tasks" in
            T004) just _accept-000-t004 ;;
            T011) just _accept-000-t011 ;;
        esac
        exit 0
    fi
    if [[ "$feature" == "specs/050-role-workspaces-and-budgets" ]]; then
        case "$tasks" in
            T008|T010|T003|T011|T012|T013|T014|T015|T016|T009|T007|T004|T005|T006) just _accept-050 "$tasks" ;;
            *) printf 'No fixed acceptance for feature 050 unit %s\n' "$tasks" >&2; exit 1 ;;
        esac
        exit 0
    fi
    if [[ "$feature" == "specs/002-task-bound-commits" ]]; then
        case "$tasks" in
            T007|T008|T009|T005|T006) just _accept-002 "$tasks" ;;
            *) printf 'No fixed acceptance for feature 002 unit %s\n' "$tasks" >&2; exit 1 ;;
        esac
        exit 0
    fi
    [[ "$feature" == "specs/049-systemic-issue-investigation" ]] || exit 0
    case "$tasks" in
        T001) just _accept-049-t001 ;;
        T002) just _accept-049-t002 ;;
        T003) just _accept-049-t003 ;;
        T004) just _accept-049-t004 ;;
        T005) just _accept-049-t005 ;;
        T006) just _accept-049-t006 ;;
        T007) just _accept-049-t007 ;;
        T008) just _accept-049-t008 ;;
        T010) just _accept-049-t010 ;;
        *) printf 'No fixed acceptance for feature 049 unit %s\n' "$tasks" >&2; exit 1 ;;
    esac

[private]
_accept-050 task:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/{{task}}-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    bound() { run_case "$1" just test-task-bound-commits "TaskBoundCommitTest.test_$1"; }
    clock_cases() {
        run_case workflow-definitions just check-workflow-definitions
        bound bound_unit_over_its_budget_is_visible
        bound blocked_time_is_not_used
        bound idle_time_is_not_used
        bound landed_unit_carries_its_hours
        bound planning_revision_rebinds_a_corrected_record
    }
    recovery_cases() {
        clock_cases
        bound existing_delivery_recovers_hours_from_commit_time
    }
    case "{{task}}" in
        T008)
            run_case workflow-definitions just check-workflow-definitions
            bound foreign_prerequisite_waits_until_published
            bound foreign_prerequisite_of_a_later_unit_does_not_stop_the_first
            bound unknown_foreign_prerequisite_waits_and_is_named
            bound foreign_prerequisite_without_network
            bound invalid_prerequisite_stops_task_publication ;;
        T010)
            run_case debt-rows test "$(grep -c 'Contribution review 1 (run 5903f907)' specs/050-role-workspaces-and-budgets/debt.md)" = 3 ;;
        T003|T016) clock_cases ;;
        T011) recovery_cases ;;
        T012)
            recovery_cases
            bound bound_existing_delivery_requires_budget_trailer
            bound existing_delivery_with_trailer_keeps_hours
            bound legacy_delivery_during_open_pause ;;
        T014|T015)
            bound landed_unit_carries_its_hours
            bound planning_revision_rebinds_a_corrected_record
            bound existing_delivery_recovers_hours_from_commit_time
            bound bound_existing_delivery_requires_budget_trailer ;;
        T013)
            bound planning_revision_rebinds_a_corrected_record
            bound bound_existing_delivery_requires_budget_trailer ;;
        T009)
            run_case workflow-definitions just check-workflow-definitions
            bound overrun_milestone_is_planned_again
            bound milestones_of_two_features_are_counted_apart ;;
        T007)
            run_case budget-report just test-file scripts/tests/test_budget_report.py
            run_case milestone just _accept-050-v1-1a ;;
        T004)
            run_case roles just test-file spec-kit/workflows/test_roles.py
            root="$(mktemp -d)"
            run_case materialise python3 spec-kit/workflows/roles.py materialise --role core --task T197 --root "$root"
            run_case check python3 spec-kit/workflows/roles.py check --role core --root "$root" ;;
        T005)
            run_case role-diff just test-file spec-kit/workflows/test_role_diff.py
            run_case workflow-definitions just check-workflow-definitions
            bound native_commit_checks_the_role ;;
        T006)
            run_case apply python3 spec-kit/workflows/protect.py apply
            run_case check python3 spec-kit/workflows/protect.py check
            run_case probe python3 spec-kit/workflows/protect.py probe cas-dsl
            run_case milestone just _accept-050-v1-1b ;;
        *) printf 'No fixed acceptance for feature 050 unit %s\n' "{{task}}" >&2; exit 1 ;;
    esac

[private]
_accept-050-v1-1a:
    just _accept-050 T008
    just _accept-050 T010
    just _accept-050 T012
    just _accept-050 T013
    just _accept-050 T014
    just _accept-050 T015
    just _accept-050 T009
    just test-file scripts/tests/test_budget_report.py

[private]
_accept-002 target:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/{{target}}-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    bound() { run_case "$1" just test-task-bound-commits "TaskBoundCommitTest.test_$1"; }
    red() {
        local name="$1" reason="$2"
        local log="$log_dir/{{target}}-$name.log" status=0
        local started="$SECONDS"
        just test-task-bound-commits "TaskBoundCommitTest.test_$name" > "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s\n' "$status" "$((SECONDS - started))" >> "$log"
        cat "$log"
        [[ "$status" != 0 ]] || { printf 'test_%s passed before its implementation\n' "$name" >&2; exit 1; }
        grep -qF -- "$reason" "$log" || { printf 'test_%s failed without the reason: %s\n' "$name" "$reason" >&2; exit 1; }
    }
    feature=specs/002-task-bound-commits
    case "{{target}}" in
        T007)
            red planning_revision_releases_a_bound_unit_the_planner_replaced 'Only the await-plan gate may bind a corrected approved plan revision'
            red planning_revision_refusals 'Only the await-plan gate may bind a corrected approved plan revision'
            red planning_revision_after_a_review_without_a_binding 'Only the await-plan gate may bind a corrected approved plan revision' ;;
        T008)
            run_case workflow-definitions just check-workflow-definitions
            bound planning_revision_releases_a_bound_unit_the_planner_replaced
            bound planning_revision_after_a_review_without_a_binding
            bound planning_revision_refusals
            bound review_return_binds_under_commissioned_scope_of_issue_run
            bound two_units_land_as_two_bound_commits ;;
        T009)
            run_case workflow-definitions just check-workflow-definitions
            run_case readme-route test "$(grep -c 'planning revision' spec-kit/workflows/README.md)" -ge 3
            run_case readme-old-clause test "$(grep -c 'fresh allocator binding' spec-kit/workflows/README.md || true)" = 0
            just _accept-002 v1.1 ;;
        v1.0)
            bound two_units_land_as_two_bound_commits ;;
        v1.1)
            bound planning_revision_releases_a_bound_unit_the_planner_replaced
            bound planning_revision_after_a_review_without_a_binding
            bound planning_revision_refusals ;;
        v1.1-delivery)
            just _accept-002 v1.1
            just _accept-002 T005
            just _accept-002 T006 ;;
        T005)
            run_case enrolled bash -c "sed -n '/^install:/,/^[^ ]/p' justfile | grep -qF 'git config speckit.nativeGit true'"
            git fetch -q origin main
            units() {
                local task="$1"
                git log origin/main --format='%H' --grep "^Spec-Kit-Run: 930872a4$" --grep "^Spec-Kit-Tasks: $task$" --all-match
            }
            first=$(units T007); second=$(units T008)
            [[ $(wc -w <<< "$first") == 1 && $(wc -w <<< "$second") == 1 ]] || {
                printf 'Expected one commit each for T007 and T008 of run 930872a4 on origin/main\n' >&2; exit 1;
            }
            changed() {
                git diff-tree --no-commit-id --name-only -r "$1" \
                    | grep -v -e "^$feature/tasks.md$" -e '^records/timing/' -e '/records/timing/' | sort
            }
            declared() { sed -n "/^### Unit [0-9]*: $1$/,/^Budget:/s/^Paths: //p" "$feature/tasks.md" | tr ',' '\n' | sed 's/^ *//'; }
            within() {
                local path pattern found
                while read -r path; do
                    found=0
                    while read -r pattern; do
                        [[ -n "$pattern" ]] || continue
                        if [[ "$path" == $pattern ]]; then found=1; break; fi
                    done < <(declared "$2")
                    [[ "$found" == 1 ]] || { printf '%s of %s is not in the Paths of %s\n' "$path" "$1" "$2" >&2; exit 1; }
                done < <(changed "$1")
            }
            within "$first" T007
            within "$second" T008
            [[ -z $(comm -12 <(changed "$first") <(changed "$second")) ]] || {
                printf 'The T007 and T008 commits share paths\n' >&2; exit 1;
            }
            run_case published git merge-base --is-ancestor "$second" origin/main ;;
        T006)
            mirrors="${SPECKIT_MIRRORS:-$HOME/.local/share/speckit-allocate}"
            mirror="$mirrors/dzackgarza/chat-on-steroids.git"
            [[ -d "$mirror" ]] || git clone -q --bare --single-branch --filter=blob:none https://github.com/dzackgarza/chat-on-steroids.git "$mirror"
            git -C "$mirror" fetch -q origin +main:main
            list=$(git -C "$mirror" show main:specs/016-install-without-app/tasks.md)
            run_case checked bash -c 'grep -q "^- \[x\] T001 " <<< "$1" && grep -q "^- \[x\] T002 " <<< "$1"' _ "$list" ;;
        *) printf 'No fixed acceptance for feature 002 target %s\n' "{{target}}" >&2; exit 1 ;;
    esac

[private]
_accept-000-t004:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T004-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case cut-publishes-finalized-runs just test-native-timing-publication NativeTimingPublicationTest.test_cut_publishes_finalized_runs
    run_case cut-includes-other-run-and-worktree-records just test-native-timing-publication NativeTimingPublicationTest.test_cut_includes_other_run_and_worktree_records
    run_case listed-paths-exclude-published-records just test-native-timing-publication NativeTimingPublicationTest.test_listed_paths_exclude_published_records
    run_case post-cut-hook-records-stay-pending just test-native-timing-publication NativeTimingPublicationTest.test_post_cut_hook_records_stay_pending
    run_case next-checkpoint-publishes-prior-hook-records just test-native-timing-publication NativeTimingPublicationTest.test_next_checkpoint_publishes_prior_hook_records
    run_case trivial-commit-publishes-none just test-native-timing-publication NativeTimingPublicationTest.test_trivial_commit_publishes_none
    run_case commit-step-without-commit-publishes-none just test-native-timing-publication NativeTimingPublicationTest.test_commit_step_without_commit_publishes_none
    run_case ignored-records-are-published just test-native-timing-publication NativeTimingPublicationTest.test_ignored_records_are_published
    run_case fresh-checkout-reads-published-records just test-native-timing-publication NativeTimingPublicationTest.test_fresh_checkout_reads_published_records
    run_case finalization-failure-keeps-pending just test-native-timing-publication NativeTimingPublicationTest.test_finalization_failure_keeps_pending
    run_case two-units just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits
    run_case native-failure-output just test-task-bound-commits TaskBoundCommitTest.test_explicit_checkpoint_inputs_and_native_failure_output

[private]
_accept-000-t011:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T011-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case cut-publishes-finalized-runs just test-native-timing-publication NativeTimingPublicationTest.test_cut_publishes_finalized_runs
    run_case cut-includes-other-run-and-worktree-records just test-native-timing-publication NativeTimingPublicationTest.test_cut_includes_other_run_and_worktree_records
    run_case listed-paths-exclude-published-records just test-native-timing-publication NativeTimingPublicationTest.test_listed_paths_exclude_published_records
    run_case post-cut-hook-records-stay-pending just test-native-timing-publication NativeTimingPublicationTest.test_post_cut_hook_records_stay_pending
    run_case next-checkpoint-publishes-prior-hook-records just test-native-timing-publication NativeTimingPublicationTest.test_next_checkpoint_publishes_prior_hook_records
    run_case trivial-commit-publishes-none just test-native-timing-publication NativeTimingPublicationTest.test_trivial_commit_publishes_none
    run_case commit-step-without-commit-publishes-none just test-native-timing-publication NativeTimingPublicationTest.test_commit_step_without_commit_publishes_none
    run_case ignored-records-are-published just test-native-timing-publication NativeTimingPublicationTest.test_ignored_records_are_published
    run_case fresh-checkout-reads-published-records just test-native-timing-publication NativeTimingPublicationTest.test_fresh_checkout_reads_published_records
    run_case finalization-failure-keeps-pending just test-native-timing-publication NativeTimingPublicationTest.test_finalization_failure_keeps_pending
    run_case published-head-skips-the-push just test-file scripts/tests/test_native_push_without_outgoing.py NativePushWithoutOutgoingTest.test_published_head_skips_the_push
    run_case outgoing-commit-pushes-through-the-hook just test-file scripts/tests/test_native_push_without_outgoing.py NativePushWithoutOutgoingTest.test_outgoing_commit_pushes_through_the_hook

[private]
_accept-shared-host-repair:
    #!/usr/bin/env python3
    import subprocess
    import sys
    import unittest
    sys.path.insert(0, "scripts/tests")
    from test_reclaim import ReclaimTest
    from test_install_delivered_source import InstallDeliveredSourceTest

    for recipe, suite in (("test-reclaim", ReclaimTest), ("test-install-delivered-source", InstallDeliveredSourceTest)):
        for name in unittest.defaultTestLoader.getTestCaseNames(suite):
            command = ["just", recipe, f"{suite.__name__}.{name}"]
            print(*command, flush=True)
            subprocess.run(command, check=True)

[private]
_accept-049-t001:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T001-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case f1-and-f2 just test-systemic-investigation SystemicInvestigationTest.test_f1_and_f2_mechanical_admission
    run_case false-decisive-label just test-systemic-investigation SystemicInvestigationTest.test_false_decisive_label_requires_adverse_independent_assessment
    run_case commission-isolation just test-systemic-investigation SystemicInvestigationTest.test_commission_is_owner_bound_and_review_user_isolated
    run_case same-issue-association just test-systemic-investigation SystemicInvestigationTest.test_same_issue_investigation_repair_association
    run_case strict-models just test-operation-contract OperationContractTest.test_strict_records_refuse_illegal_states
    run_case commit-message just test-task-bound-commits TaskBoundCommitTest.test_commit_message_file_selects_and_blocks_native_unit_acceptance

[private]
_accept-049-t002:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T002-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case frozen-guards just test-task-bound-commits TaskBoundCommitTest.test_uncommissioned_frozen_execute_guards_are_atomic
    run_case no-plan-route just test-task-bound-commits TaskBoundCommitTest.test_assignment_routes_no_plan_investigation_then_reviewed_repair
    run_case commission-admits just test-systemic-investigation SystemicInvestigationTest.test_commission_is_owner_bound_and_review_user_isolated
    run_case initial-contract just test-operation-contract OperationContractTest.test_initial_contract_is_required_and_reaches_worker
    run_case two-units just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits
    run_case focused-preparation just test-task-bound-commits TaskBoundCommitTest.test_focused_preparation_returns_to_the_bound_unit_before_commit
    run_case bind-cross-feature just test-task-bound-commits TaskBoundCommitTest.test_bind_respects_cross_feature_prerequisites
    run_case landed-provider just test-task-bound-commits TaskBoundCommitTest.test_only_a_landed_provider_releases_cutover
    run_case commit-rechecks just test-task-bound-commits TaskBoundCommitTest.test_commit_rechecks_the_provider
    run_case grouped-returned just test-task-bound-commits TaskBoundCommitTest.test_grouped_returned_work
    run_case bind-decomposition just test-task-bound-commits TaskBoundCommitTest.test_bind_after_consumed_decomposition
    run_case explicit-checkpoint just test-task-bound-commits TaskBoundCommitTest.test_explicit_checkpoint_inputs_and_native_failure_output
    run_case suffixed-planner just test-task-bound-commits TaskBoundCommitTest.test_suffixed_planner_task_binds_in_declared_order
    run_case route-without-tasks just test-task-bound-commits TaskBoundCommitTest.test_route_without_task_list_has_no_binding
    run_case convergence-audit just test-speckit-recovery OwnerWorkflowGateTest.test_convergence_reaches_audit_gate_without_codex_cli
    run_case unit-lands-peer just test-speckit-recovery OwnerWorkflowGateTest.test_unit_lands_when_another_writer_publishes_first
    run_case ordered-units just test-speckit-recovery OwnerWorkflowGateTest.test_workflow_commits_and_pushes_each_task_unit_in_order
    run_case exhausted-writing just test-speckit-recovery OwnerWorkflowGateTest.test_exhausted_writing_run_requires_linked_successor
    run_case repeated-failure just test-speckit-recovery OwnerWorkflowGateTest.test_run_whose_native_step_repeats_its_failure_gets_a_linked_successor
    run_case landed-waits just test-speckit-recovery OwnerWorkflowGateTest.test_landed_task_unit_waits_for_the_next_unit
    run_case too-large just test-speckit-recovery OwnerWorkflowGateTest.test_too_large_unit_stops_implementation_until_its_decomposition_completes
    run_case planning-flaw just test-speckit-recovery OwnerWorkflowGateTest.test_reviewed_planning_flaw_ends_the_implementing_run_for_a_revise_successor
    run_case native-retry-gate just test-speckit-recovery OwnerWorkflowGateTest.test_native_start_and_next_return_the_retry_gate
    run_case research-fixed-task just test-research-task-workflow ResearchTaskWorkflowTest.test_fixed_task_review_recovery_and_publication
    run_case research-frozen-result just test-research-task-workflow ResearchTaskWorkflowTest.test_frozen_result_consumer_recovers_completed_native_review
    run_case research-external-delivery just test-research-task-workflow ResearchTaskWorkflowTest.test_external_delivery_requires_independent_acceptance
    run_case research-obstruction just test-research-task-workflow ResearchTaskWorkflowTest.test_obstruction_returns_to_scouting_without_using_an_attempt
    run_case research-statement-required just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow
    run_case research-feature-change just test-research-task-workflow ResearchTaskWorkflowTest.test_changed_bound_feature_artifact_returns_to_planning
    run_case research-planner-reviews just test-research-task-workflow ResearchTaskWorkflowTest.test_planner_reviews_and_publication
    run_case research-planning-rejections just test-research-task-workflow ResearchTaskWorkflowTest.test_planning_rejections_require_the_affected_independent_review
    run_case repository-assignment just test-repository-assignment

[private]
_accept-049-t003:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T003-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case native-main-preflight just test-task-bound-commits TaskBoundCommitTest.test_native_main_preflight_precedes_mutation
    run_case isolated-branch-start just test-task-bound-commits TaskBoundCommitTest.test_isolated_branch_start_is_refused_and_preserves_local_main
    run_case native-reclaim just test-reclaim ReclaimTest.test_native_main_reclaim_requires_every_delivery_revision
    run_case non-native-reclaim just test-reclaim ReclaimTest.test_non_native_reclaim_retains_remote_branch_rule
    run_case two-units just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits

[private]
_accept-049-t004:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T004-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case effective-permissions just test-orchestrator-permissions OrchestratorPermissionTest.test_effective_permissions_and_real_denied_operations

[private]
_accept-049-t005:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T005-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case compliant just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_compliant_orientation_and_in_bound_operations_are_preserved
    run_case continued-activity just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_continued_activity_exhaustion_recovers_same_occurrence
    run_case idle-silence just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_idle_silence_exhaustion_skips_interrupt_and_recovers
    run_case unknown-owner just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_unknown_owner_and_strict_api_failures_preserve
    run_case same-bound-wrong-command just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_same_bound_wrong_command_is_reclaimed
    run_case finished-idle-inbound just test-operation-contract OperationContractTest.test_finished_idle_and_inbound_are_distinct_outcomes
    run_case same-bound-wrong-operation just test-operation-contract OperationContractTest.test_same_bound_wrong_operation_is_not_preserved

[private]
_accept-049-t006:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T006-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case selected-intake just test-repository-issue-cycle RepositoryIssueCycleTest.test_selected_intake_and_no_session_empty
    run_case legacy-migration just test-repository-issue-cycle RepositoryIssueCycleTest.test_two_legacy_roots_migrate_before_timer_enablement
    run_case attended-preserved just test-repository-issue-cycle RepositoryIssueCycleTest.test_attended_unrelated_active_work_is_preserved

[private]
_accept-049-t007:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T007-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case filtered-states just test-openmath-orchestrator OpenMathOrchestratorTest.test_filtered_states_take_native_reconciliation_actions
    run_case concrete-action just test-openmath-orchestrator OpenMathOrchestratorTest.test_cycle_requires_concrete_action_before_pause
    run_case forty-gib just test-openmath-orchestrator OpenMathOrchestratorTest.test_ordinary_write_at_forty_gib_is_not_capacity_blocked
    run_case empty-preflight just test-openmath-cycle-reap OpenMathCycleReapTest.test_empty_preflight_creates_no_session_or_cycle
    run_case independent-lanes just test-openmath-allocate AllocateTest.test_independent_work_continues_during_environment_failure
    run_case operation-fit just test-openmath-orchestrator OpenMathOrchestratorTest.test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate
    run_case refused-recorded just test-openmath-allocate AllocateTest.test_a_refused_start_is_recorded_in_the_lane_index
    run_case refused-not-allocated just test-openmath-allocate AllocateTest.test_a_refused_start_is_not_allocated_again
    run_case full-orchestrator just test-openmath-orchestrator
    run_case stuck-recovery just test-file scripts/tests/test_openmath_orchestrator.py OpenMathOrchestratorTest.test_a_stuck_lane_gets_recovery_instead_of_crashing_selection
    run_case holderless-recovery just test-file scripts/tests/test_openmath_orchestrator.py OpenMathOrchestratorTest.test_a_holderless_stuck_lane_recovers_through_the_selected_idle_chat
    run_case orchestrator-model just check-orchestrator-model

[private]
_accept-049-t010: _accept-049-t007

[private]
_accept-049-t008:
    #!/usr/bin/env bash
    set -euo pipefail
    log_dir=".specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance"
    mkdir -p "$log_dir"
    run_case() {
        local name="$1"
        shift
        local log="$log_dir/T008-$name.log"
        printf 'command:' > "$log"
        printf ' %q' "$@" >> "$log"
        printf '\nstart: %s\n' "$(date -Iseconds)" >> "$log"
        local started="$SECONDS" status=0
        "$@" >> "$log" 2>&1 || status="$?"
        printf 'exit=%s elapsed_seconds=%s end: %s\n' "$status" "$((SECONDS - started))" "$(date -Iseconds)" >> "$log"
        cat "$log"
        [[ "$status" == 0 ]] || exit "$status"
    }
    run_case installer just test-install-delivered-source
    run_case operational just test-systemic-operational SystemicOperationalAcceptanceTest.test_original_f1_to_f5_consumers

[doc("Validate the publishing checkout's OpenCode config without writing it, then check outgoing syntax.")]
[private]
test-push:
    @uv run --no-sync --project "{{ opencode_dir }}" python -B "{{ justfile_directory() }}/opencode/scripts/build_config.py" --check
    @ai-review-ci local-check --scope push

[doc("Build configuration and run complete documentation and skill validation in CI.")]
[private]
test-ci: build check-plan-task-dirs test
    @just --justfile {{ justfile() }} _accept-shared-host-repair
    @python3 ~/ai-review-ci/scripts/ci-triage.py docs-and-configs --caller-check python-lint lint-python --caller-check typescript-lint lint-js --caller-check python-types mypy

[doc("Install all symlinks and environment variables")]
[private]
install:
    #!/usr/bin/env bash
    set -euo pipefail

    if sh "{{ justfile_directory() }}/scripts/install-delivered-source" "{{ repo }}"; then
        exit 0
    else
        result=$?
        [[ "$result" == 3 ]] || exit "$result"
    fi

    echo "Verifying repository targets..."
    for target in "{{ agents_md }}" "{{ skills_dir }}" \
                  "{{ tmux_conf }}" "{{ tmux_powerline_config }}" \
                  "{{ tmux_powerline_theme }}"; do
        if [ ! -e "$target" ]; then
            echo "Error: Target $target does not exist. Aborting."
            exit 1
        fi
    done
    echo "✓ All repository targets exist."

    mkdir -p "{{ claude_home }}" "{{ codex_home }}" "{{ gemini_home }}" \
             "{{ qoder_home }}" "{{ home }}/.config" "{{ kilo_home }}" \
             "{{ agents_home }}" "{{ kilocode_home }}" "{{ opencode_root }}" "{{ home }}/.config/agents"

    ln -snf "{{ agents_md }}" "{{ claude_home }}/CLAUDE.md"
    ln -snfT "{{ opencode_dir }}/workflows" "{{ claude_home }}/workflows"
    ln -snf "{{ agents_md }}" "{{ codex_home }}/AGENTS.md"
    ln -snf "{{ agents_md }}" "{{ gemini_home }}/GEMINI.md"
    ln -snf "{{ agents_md }}" "{{ kilo_home }}/AGENTS.md"
    ln -snf "{{ agents_md }}" "{{ home }}/.config/AGENTS.md"
    ln -snf "{{ agents_md }}" "{{ gemini_home }}/AGENTS.md"
    just --justfile {{ repo }}/justfile _link-opencode-home

    ln -snf "{{ tmux_conf }}" "{{ home }}/.tmux.conf"
    mkdir -p "{{ home }}/.config/tmux-powerline/themes"
    ln -snf "{{ tmux_powerline_theme }}" "{{ home }}/.config/tmux-powerline/themes/my-theme.sh"
    ln -snf "{{ tmux_powerline_config }}" "{{ home }}/.config/tmux-powerline/config.sh"
    mkdir -p "{{ home }}/.config/tmux-restore/agents"
    ln -snf "{{ dotfiles_dir }}/tmux-restore/tmux.conf" "{{ home }}/.config/tmux-restore/tmux.conf"
    for agent_script in "{{ tmux_restore_agents_dir }}"/*.sh; do
        [ -f "$agent_script" ] && ln -snf "$agent_script" "{{ home }}/.config/tmux-restore/agents/$(basename "$agent_script")"
    done
    mkdir -p "{{ home }}/.config/systemd/user" "{{ home }}/.local/bin" "{{ home }}/.local/libexec"
    ln -snf "{{ tmux_bin_dir }}/tmr" "{{ home }}/.local/bin/tmr"
    ln -snf "{{ repo }}/home-justfile" "{{ home }}/justfile"
    ln -snf "{{ repo }}/scripts/worker-scratch-clean" "{{ home }}/.local/libexec/worker-scratch-clean"
    just --justfile {{ quote(repo / "justfile") }} _install-uv-launcher
    just --justfile {{ quote(repo / "justfile") }} _update-uv
    just --justfile {{ quote(repo / "justfile") }} _install-production-python-host
    ln -snf "{{ tmux_systemd_dir }}/tmux-autosave.service" "{{ home }}/.config/systemd/user/tmux-autosave.service"
    ln -snf "{{ tmux_systemd_dir }}/tmux-autosave.timer" "{{ home }}/.config/systemd/user/tmux-autosave.timer"
    ln -snf "{{ tmux_systemd_dir }}/home-clean.service" "{{ home }}/.config/systemd/user/home-clean.service"
    ln -snf "{{ tmux_systemd_dir }}/home-clean.timer" "{{ home }}/.config/systemd/user/home-clean.timer"
    ln -snf "{{ tmux_systemd_dir }}/worker-scratch-clean.service" "{{ home }}/.config/systemd/user/worker-scratch-clean.service"
    ln -snf "{{ tmux_systemd_dir }}/worker-scratch-clean.timer" "{{ home }}/.config/systemd/user/worker-scratch-clean.timer"
    ln -snf "{{ tmux_systemd_dir }}/openmath-cycle.service" "{{ home }}/.config/systemd/user/openmath-cycle.service"
    ln -snf "{{ tmux_systemd_dir }}/repository-issue-cycle.service" "{{ home }}/.config/systemd/user/repository-issue-cycle.service"
    ln -snf "{{ tmux_systemd_dir }}/repository-issue-cycle.timer" "{{ home }}/.config/systemd/user/repository-issue-cycle.timer"
    if command -v systemctl >/dev/null 2>&1 && systemctl --user status >/dev/null 2>&1; then
        migration_receipt="{{ justfile_directory() }}/.specify/workflows/runs/1012aa27/assert-migrated-receipt.json"
        enable_repository_timer=true
        if systemctl --user is-enabled repository-issue-cycle.timer >/dev/null 2>&1; then
            :
        elif ! jq -e '.decision == "enable-general-timer" and .old_roots_inactive_and_archived == true and .unfinished_owned_automations == 0 and .returns_consumed_or_replacements_live == true and .attended_unrelated_active_work_preserved == true and .source_preserved == true' "$migration_receipt" >/dev/null 2>&1; then
            echo "Withholding repository-issue-cycle.timer enablement without assert-migrated receipt: $migration_receipt" >&2
            enable_repository_timer=false
        fi
        systemctl --user daemon-reload
        systemctl --user enable --now home-clean.timer
        systemctl --user enable --now worker-scratch-clean.timer
        systemctl --user enable --now tmux-autosave.timer
        if [[ "{{ repo }}" -ef "$HOME/Dropbox/repos/ai" ]]; then
            systemctl --user link "{{ tmux_systemd_dir }}/production-sync.service" "{{ tmux_systemd_dir }}/production-sync.timer"
            systemctl --user enable --now production-sync.timer
            systemctl --user link "{{ tmux_systemd_dir }}/itree-adopt.service" "{{ tmux_systemd_dir }}/itree-adopt.timer"
            systemctl --user enable --now itree-adopt.timer
            systemctl --user link "{{ tmux_systemd_dir }}/speckit-register-sync.service" "{{ tmux_systemd_dir }}/speckit-register-sync.path"
            systemctl --user enable --now speckit-register-sync.path
            if [[ $(hostname) == "$(cat "{{ repo }}/production-python/lock-host")" ]]; then
                systemctl --user link "{{ tmux_systemd_dir }}/production-python-lock.service" "{{ tmux_systemd_dir }}/production-python-lock.timer" "{{ tmux_systemd_dir }}/production-python-lock.path"
                systemctl --user enable --now production-python-lock.timer production-python-lock.path
            fi
        fi
        if [ "$enable_repository_timer" = true ]; then
            systemctl --user enable --now repository-issue-cycle.timer
        fi
    fi
    just --justfile {{ quote(repo / "justfile") }} install-safety-net

    if [ -d "{{ qoder_home }}/skills" ] && [ ! -L "{{ qoder_home }}/skills" ]; then
        echo "Found existing Qoder skills at {{ qoder_home }}/skills"
        for skill_dir in "{{ qoder_home }}/skills"/*/; do
            if [ -d "$skill_dir" ] && [ -f "$skill_dir/SKILL.md" ]; then
                skill_name=$(basename "$skill_dir")
                target="{{ skills_dir }}/$skill_name"
                if [ -d "$target" ]; then
                    echo "  Skill '$skill_name' already exists in repo (delete ours to adopt theirs)"
                else
                    echo "  Importing Qoder skill '$skill_name' into repo"
                    cp -r "$skill_dir" "$target"
                fi
            fi
        done
    fi

    for dir in "{{ claude_home }}/skills" "{{ codex_home }}/skills" \
               "{{ agents_home }}/skills" "{{ home }}/.config/agents/skills" \
               "{{ kilocode_home }}/skills" "{{ qoder_home }}/skills" \
               "{{ gemini_home }}/skills" "{{ gemini_home }}/antigravity-cli/skills"; do
        if [ -d "$dir" ] && [ ! -L "$dir" ]; then
            mv "$dir" "$dir.bak.$(date +%Y%m%d%H%M%S)"
        fi
    done
    ln -snf "{{ skills_dir }}" "{{ claude_home }}/skills"
    ln -snf "{{ skills_dir }}" "{{ codex_home }}/skills"
    ln -snf "{{ skills_dir }}" "{{ agents_home }}/skills"
    ln -snf "{{ skills_dir }}" "{{ home }}/.config/agents/skills"
    ln -snf "{{ skills_dir }}" "{{ kilocode_home }}/skills"
    ln -snf "{{ skills_dir }}" "{{ qoder_home }}/skills"
    mkdir -p "{{ gemini_home }}/antigravity-cli"
    ln -snf "{{ skills_dir }}" "{{ gemini_home }}/antigravity-cli/skills"
    ln -snf "{{ skills_dir }}" "{{ gemini_home }}/skills"

    just --justfile {{ repo }}/justfile _update-shell-rc
    just --justfile {{ repo }}/justfile _install-skill-cli
    just --justfile {{ repo }}/justfile _install-specify-cli
    just --justfile {{ repo }}/justfile _install-speckit-structured
    just --justfile {{ repo }}/justfile install-speckit-flow
    just --justfile {{ repo }}/justfile install-plugins

    echo "✓ Environment installed"
    echo ""
    echo "Symlink targets (actual):"
    printf "%-30s -> %s\n" "~/.gemini/GEMINI.md" "$(readlink {{ gemini_home }}/GEMINI.md)"
    printf "%-30s -> %s\n" "~/.gemini/AGENTS.md" "$(readlink {{ gemini_home }}/AGENTS.md)"
    printf "%-30s -> %s\n" "~/.config/opencode" "$(readlink {{ opencode_home }})"

[private]
_install-skill-cli:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p "{{ skill_config_dir }}"
    if [[ ! -f "{{ skill_config }}" ]]; then
        cp "{{ skill_cli_dir }}/config.toml" "{{ skill_config }}"
    fi
    if [[ ! -r $HOME/.local/share/production-python/members ]]; then
        uv tool install --force "{{ skill_cli_dir }}"
    fi

[private]
_install-specify-cli:
    uv tool install --force specify-cli --from "git+https://github.com/dzackgarza/spec-kit.git@{{ specify_cli_release }}"

[private]
_install-speckit-structured:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ ! -r $HOME/.local/share/production-python/members ]]; then
        uv tool install --force "{{ justfile_directory() }}/spec-kit/structured"
    fi

[doc("Put the uv launcher first on PATH. The real uv moves to ~/.local/libexec/uv once (specs/052-shared-python-environment/contracts/launcher.md).")]
[private]
_install-uv-launcher: && _uv-launcher-options
    #!/usr/bin/env bash
    set -euo pipefail
    bin="$HOME/.local/bin" lib="$HOME/.local/libexec/uv"
    mkdir -p "$lib"
    if [[ ! -e $lib/uv ]]; then
        if [[ ! -e $bin/uv || ! -e $bin/uvx ]]; then
            echo "No uv and uvx in $bin to move. Install uv with its installer first." >&2
            exit 1
        fi
        mv "$bin/uv" "$bin/uvx" "$lib/"
    fi
    receipt="$HOME/.config/uv/uv-receipt.json"
    if [[ -f $receipt && $(jq -r .install_prefix "$receipt") != "$lib" ]]; then
        jq --arg prefix "$lib" '.install_prefix = $prefix' "$receipt" > "$receipt.new"
        mv "$receipt.new" "$receipt"
    fi
    ln -sfn "$lib/uvx" "$bin/uvx"
    install -m 755 "{{ justfile_directory() }}/production-python/uv-launcher" "$bin/uv.new"
    mv "$bin/uv.new" "$bin/uv"

[doc("On the host that production-python/lock-host names, give the user manager ~/.local/bin first on PATH, so that its units find the uv launcher.")]
[private]
_install-production-python-host:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ $(hostname) != "$(cat "{{ justfile_directory() }}/production-python/lock-host")" ]]; then exit 0; fi
    mkdir -p "$HOME/.config/environment.d"
    printf 'PATH=%s/.local/bin:$PATH\n' "$HOME" > "$HOME/.config/environment.d/10-local-bin.conf"

[doc("Update the installed uv and refresh the launcher's option list.")]
[private]
_update-uv: && _uv-launcher-options
    @"{{ home }}/.local/libexec/uv/uv" self update

[doc("Write the options of the real uv that take a value, which the launcher skips together with their value.")]
[private]
_uv-launcher-options:
    #!/usr/bin/env bash
    set -euo pipefail
    lib="$HOME/.local/libexec/uv"
    { "$lib/uv" --help; "$lib/uv" run --help; } 2>/dev/null |
        sed -n 's/^ *\(-[A-Za-z], \)\{0,1\}\(--[a-z0-9-]*\) <.*/\1\2/p' |
        command tr -d ' ' | command tr ',' '\n' | sort -u > "$lib/value-options.new"
    mv "$lib/value-options.new" "$lib/value-options"

[private]
install-speckit-flow:
    #!/usr/bin/env bash
    set -euo pipefail
    bun install --cwd "{{ justfile_directory() }}/spec-kit/workflows/clerk" --frozen-lockfile
    (cd "{{ justfile_directory() }}/spec-kit/workflows/formal" && lake build flow flow-fixture)
    "{{ justfile_directory() }}/spec-kit/workflows/formal/.lake/build/bin/flow" workflows verify "{{ justfile_directory() }}"
    mkdir -p "{{ home }}/.local/bin"
    ln -snf "{{ repo }}/scripts/speckit-flow" "{{ home }}/.local/bin/speckit-flow"
    if [ "$(hostname)" = bahamut ] || [ "$(hostname)" = racknerd-dd7c4e1 ]; then
        "{{ home }}/.local/bin/speckit-flow" check-review-host
    fi
    exclude=$(git config --global --path --get core.excludesfile || printf '%s/git/ignore' "${XDG_CONFIG_HOME:-$HOME/.config}")
    mkdir -p "$(dirname "$exclude")"
    touch "$exclude"
    for pattern in '.specify/workflows/runs/' '.specify/workflows/.owner-sdd.lock'; do
        if ! grep -Fxq "$pattern" "$exclude"; then
            printf '\n%s\n' "$pattern" >> "$exclude"
        fi
    done

[doc("Refresh each repository's unmodified Spec Kit files from the installed specify-cli; commit and push only those files.")]
[private]
speckit-upgrade-repos +targets:
    #!/usr/bin/env bash
    set -uo pipefail
    failed=()
    for target in {{ targets }}; do
        echo "== $target"
        if ! (
            set -euo pipefail
            cd "$target"
            before=$(git status --porcelain=v1 -uall | sort)
            specify integration upgrade
            mapfile -t changed < <(comm -13 <(printf '%s\n' "$before") <(git status --porcelain=v1 -uall | sort) | cut -c4-)
            if [ "${#changed[@]}" -eq 0 ]; then
                echo "No Spec Kit file changed"
                exit 0
            fi
            git add -- "${changed[@]}"
            git commit -q --no-verify -m "chore(spec-kit): refresh Spec Kit files from dzackgarza/spec-kit {{ specify_cli_release }}" \
                -m "specify integration upgrade replaced the Spec Kit files whose content still matched the install manifest. The fork's templates ask for timing, performance, scale and hardening only when the request states them." \
                -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" -- "${changed[@]}"
            git pull -q --no-rebase --no-edit --no-verify
            git push -q --no-verify
        ); then
            failed+=("$target")
        fi
    done
    if [ "${#failed[@]}" -gt 0 ]; then
        printf 'Failed: %s\n' "${failed[@]}"
        exit 1
    fi

[doc("Install or refresh the OpenMath OS worker tools in its writable home.")]
[private]
setup-openmath-os:
    @bash "{{ repo }}/scripts/setup-openmath-os"

[doc("Check that this host can run the OpenMath cycle named by kind (units: one program pass; session: one OpenCode session); change nothing.")]
openmath-cycle-check kind="units":
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{ kind }}" in
        units) unit=openmath-units ;;
        session) unit=openmath-cycle; command -v opencode >/dev/null || test -x "{{ home }}/.opencode/bin/opencode" ;;
        *) echo "kind is units or session, not {{ kind }}" >&2; exit 2 ;;
    esac
    systemd-analyze --user verify "{{ tmux_systemd_dir }}/$unit.service" "{{ tmux_systemd_dir }}/$unit.timer"
    gh api repos/dzackgarza/lean-categories -q '"GitHub answers: push " + (.permissions.push | tostring)'
    openmath-status status --json >/dev/null && echo "OpenMath answers"
    echo "$unit.timer is $(systemctl --user is-enabled "$unit.timer" 2>/dev/null || true)"

[doc("Start the OpenMath cycle on this host every 15 minutes, after its check passes. Only one kind runs at a time, because each gives the open units of the plan to agents.")]
openmath-cycle-on kind="units": (openmath-cycle-check kind)
    #!/usr/bin/env bash
    set -euo pipefail
    unit=openmath-units; [ "{{ kind }}" = units ] || unit=openmath-cycle
    for other in openmath-units openmath-cycle; do
        [ "$other" = "$unit" ] || ! systemctl --user is-enabled --quiet "$other.timer" 2>/dev/null \
            || { echo "$other.timer is on; turn it off first" >&2; exit 1; }
    done
    systemctl --user link "{{ tmux_systemd_dir }}/$unit.service"
    systemctl --user enable --now "{{ tmux_systemd_dir }}/$unit.timer"
    systemctl --user list-timers "$unit.timer" --no-pager

[doc("Undo openmath-cycle-on: stop the timer and the running pass, and remove their links.")]
openmath-cycle-off kind="units":
    #!/usr/bin/env bash
    set -euo pipefail
    unit=openmath-units; [ "{{ kind }}" = units ] || unit=openmath-cycle
    systemctl --user disable --now "$unit.timer" "$unit.service"
    systemctl --user daemon-reload
    echo "$unit is off. Its records stay in {{ home }}/.local/state; the next start continues from them."

[doc("Exercise recovery through the native workflow CLI.")]
test-speckit-recovery case="OwnerWorkflowGateTest.test_exhausted_writing_run_requires_linked_successor":
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ "{{ case }}" == "OwnerWorkflowGateTest.test_exhausted_writing_run_requires_linked_successor" ]]; then
        uv run --with pyyaml --with "{{ graphql_core }}" python "{{ justfile_directory() }}/scripts/tests/test_owner_sdd_gate_options.py" {{ case }}
    else
        timeout --signal=TERM --kill-after=5s 120s uv run --with pyyaml --with "{{ graphql_core }}" python "{{ justfile_directory() }}/scripts/tests/test_owner_sdd_gate_options.py" {{ case }}
    fi

[doc("Exercise the native scoped installation boundary in a disposable checkout, or one exact case.")]
test-install-delivered-source case="":
    @timeout --signal=TERM --kill-after=5s 60s uv run --with pyyaml python "{{ justfile_directory() }}/scripts/tests/test_install_delivered_source.py" {{ case }}

[doc("Exercise the publication config validation boundary with a foreign primary checkout.")]
test-publication-config-boundary:
    @PYTHONDONTWRITEBYTECODE=1 ai-test-focus --runner pytest --python "$(uv run --no-sync --project "{{ opencode_dir }}" python -c 'import sys; print(sys.executable)')" --file "{{ justfile_directory() }}/scripts/tests/test_publication_config_boundary.py"

[doc("Exercise native task-bound commits or one exact case.")]
test-task-bound-commits case="":
    @timeout --signal=TERM --kill-after=5s 180s uv run --with pyyaml --with "{{ graphql_core }}" python "{{ justfile_directory() }}/scripts/tests/test_task_bound_commits.py" {{ case }}

[doc("Exercise native Git publication of timing records or one exact case.")]
test-native-timing-publication case="":
    @timeout --signal=TERM --kill-after=5s 60s python3 "{{ justfile_directory() }}/spec-kit/workflows/test_native_timing_publication.py" {{ case }}

[doc("Exercise native staged conflict resolution or one exact case in a disposable enrolled repository.")]
test-native-conflict-resolution case="NativeConflictResolutionTest.test_staged_resolution_resumes_native_push":
    @timeout --signal=TERM --kill-after=5s 750s uv run --with pyyaml --with "{{ graphql_core }}" python "{{ justfile_directory() }}/scripts/tests/test_native_conflict_resolution.py" {{ case }}

[doc("Exercise systemic causal admission, commissions and same-issue association, or one exact case.")]
test-systemic-investigation case="":
    cd "{{ justfile_directory() }}/scripts" && timeout --signal=TERM --kill-after=5s 60s uv run --project . python tests/test_systemic_investigation.py {{ case }}

[doc("Exercise the operation contract records and decisions of flow occurrence, or one exact case.")]
test-operation-contract case="":
    cd "{{ justfile_directory() }}/scripts" && timeout --signal=TERM --kill-after=5s 60s python3 tests/test_operation_contract.py {{ case }}

[doc("Exercise the original F1-F5 operational consumers against delivered artifacts, or one exact case.")]
test-systemic-operational case="":
    cd "{{ justfile_directory() }}/scripts" && timeout --signal=TERM --kill-after=5s 60s uv run --with pyyaml python tests/test_systemic_operational.py {{ case }}

[doc("Exercise effective Orchestrator permissions and real denied operations, or one exact case.")]
test-orchestrator-permissions case="":
    cd "{{ justfile_directory() }}/scripts" && timeout --signal=TERM --kill-after=5s 60s uv run --project . python tests/test_orchestrator_permissions.py {{ case }}

[doc("Exercise the repository issue cycle reaper, or one exact case.")]
test-repository-issue-cycle-reap case="":
    cd "{{ justfile_directory() }}/scripts" && timeout --signal=TERM --kill-after=5s 60s uv run --project . python tests/test_repository_issue_cycle_reap.py {{ case }}

[doc("Exercise the repository issue cycle wake and legacy migration, or one exact case.")]
test-repository-issue-cycle case="":
    cd "{{ justfile_directory() }}/scripts" && timeout --signal=TERM --kill-after=5s 60s uv run --with pyyaml python tests/test_repository_issue_cycle.py {{ case }}

[doc("Exercise assignment through native binding, Git publication, and final acceptance in a disposable repository.")]
test-repository-assignment:
    @timeout --signal=TERM --kill-after=5s 120s uv run --with pyyaml --with "{{ graphql_core }}" python "{{ justfile_directory() }}/scripts/tests/test_task_bound_commits.py" TaskBoundCommitTest.test_assignment_routes_no_plan_investigation_then_reviewed_repair

[doc("Exercise assigned research task binding, review recovery and publication.")]
test-research-task-workflow case="":
    @timeout --signal=TERM --kill-after=5s 450s uv run --with pyyaml python "{{ justfile_directory() }}/scripts/tests/test_research_task_workflow.py" {{ case }}

[doc("Run an orchestration cycle through the native engine: capacity outcomes and the refused cycle blocker.")]
test-openmath-orchestrator case="":
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}/scripts/tests"
    if [[ -n "{{ case }}" ]]; then
        exec timeout --signal=TERM --kill-after=5s 600s uv run --with pyyaml python test_openmath_orchestrator.py {{ case }}
    fi
    timeout --signal=TERM --kill-after=5s 600s uv run --with pyyaml python -m unittest \
        test_openmath_orchestrator test_openmath_orchestrator_prerequisites test_openmath_orchestrator_repairs test_openmath_orchestrator_recovery \
        test_openmath_orchestrator_waits

[doc("Allocate the next task of an itree-named unit from a fixture repository with captured itree and GitHub answers.")]
test-openmath-allocate case="":
    @timeout --signal=TERM --kill-after=5s 60s uv run --with pyyaml python "{{ justfile_directory() }}/scripts/tests/test_openmath_allocate.py" {{ case }}

[doc("Install the managed trash launcher in a disposable home against a stub uv.")]
test-install-managed-trash case="":
    @timeout --signal=TERM --kill-after=5s 60s uv run python "{{ justfile_directory() }}/scripts/tests/test_install_managed_trash.py" {{ case }}

[doc("Exercise the OpenMath cycle reaper and its pre-session preflight, or one exact case.")]
test-openmath-cycle-reap case="":
    @timeout --signal=TERM --kill-after=5s 60s uv run --with pyyaml python "{{ justfile_directory() }}/scripts/tests/test_openmath_cycle_reap.py" {{ case }}

[doc("Compile the Lean catalogue, prove its obligations, and regenerate the shared native definitions and dispatch declarations.")]
[private]
generate-workflows:
    @bash "{{ justfile_directory() }}/spec-kit/workflows/formal/check.sh" generate

[doc("Check an offline JSON workflow trace on stdin with the Lean transition kernel.")]
replay-workflow:
    @bash "{{ justfile_directory() }}/spec-kit/workflows/formal/check.sh" replay

[doc("Check all authored definitions, Lean certificates, native parser round trips and generated files.")]
check-workflow-definitions:
    #!/usr/bin/env bash
    set -euo pipefail
    bash "{{ justfile_directory() }}/spec-kit/workflows/formal/check.sh" definitions

[doc("Check the definitions, then that one gate no longer breaks the named laws: `just check-breaches owner-sdd deliver L5 L10`.")]
check-breaches workflow gate +laws: check-workflow-definitions
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}/spec-kit/workflows"
    if ! grep -qE '^ *- id: {{ gate }}$' "{{ workflow }}.yml"; then
        echo "{{ workflow }}.yml has no gate {{ gate }}" >&2; exit 1
    fi
    awk -F'\t' -v workflow='{{ workflow }}' -v gate='{{ gate }}' -v laws=' {{ laws }} ' '
        $2 == workflow && $3 == gate && $5 == "breach" && index(laws, " " $1 " ") { print; left++ }
        END { if (left) { print left " breaches left" > "/dev/stderr"; exit 1 } }' breaches.tsv

[doc("Check that every invariant marked proved, or the named ones, has a proof about the running program.")]
check-invariants *ids:
    @bash "{{ justfile_directory() }}/spec-kit/workflows/invariants/check.sh" {{ ids }}

[doc("Check the form of a review table: `just check-review decide`, or `just check-review stage unnamed FIRST LAST` for a part.")]
check-review name *part:
    @python3 "{{ justfile_directory() }}/spec-kit/workflows/invariants/review.py" "{{ name }}" {{ part }}

[doc("Record the accepted invariant proofs in the list of invariants and refresh its counts.")]
record-invariants: check-invariants
    @python3 "{{ justfile_directory() }}/spec-kit/workflows/invariants/record.py"

[doc("Prove control progress in Lean, check the generated TLA+ rules and prove the allocator theorems. No dispatch.")]
check-workflow-proofs: check-allocator-model check-orchestrator-model
    @bash "{{ justfile_directory() }}/spec-kit/workflows/formal/check.sh"

[doc("Model-check the allocator with TLC: Allocator and Independent pass; each other config is a witness that the property fails without its mechanism.")]
check-allocator-model:
    #!/usr/bin/env bash
    set -euo pipefail
    jar="${TLA2TOOLS:-/usr/share/java/tla-toolbox/tla2tools.jar}"
    echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  $jar" | sha256sum -c --quiet
    cd "{{ justfile_directory() }}/spec-kit/workflows/allocator"
    meta=$(mktemp -d)
    trap 'trash "$meta"' EXIT
    status=0
    for row in Allocator:0 Independent:0 NoRefusalRecord:12 NoTaskHold:12 NoPrerequisites:12 NoStartedMark:12 NoStatementGate:12 NoStatementSuccessor:13; do
        IFS=: read -r cfg expected <<< "$row"
        code=0
        java -Xmx512m -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers 1 -fp 0 -seed 0 \
            -metadir "$meta/$cfg" -config "$cfg.cfg" Allocator.tla > "$meta/$cfg.txt" 2>&1 || code=$?
        echo "$cfg: exit $code, expected $expected"
        if [ "$code" != "$expected" ]; then
            cat "$meta/$cfg.txt"
            status=1
        fi
    done
    exit $status

[doc("Model-check the orchestration decision procedure with TLC: Decision, HoldDecision, Orchestrator, Prerequisite, Research and DeadHold pass; negative controls must fail.")]
check-orchestrator-model:
    #!/usr/bin/env bash
    set -euo pipefail
    jar="${TLA2TOOLS:-/usr/share/java/tla-toolbox/tla2tools.jar}"
    echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  $jar" | sha256sum -c --quiet
    cd "{{ justfile_directory() }}/spec-kit/workflows/openmath-cycle"
    meta=$(mktemp -d)
    trap 'trash "$meta"' EXIT
    status=0
    for row in Decision:0 Research:0 OldResearch:12 OldDecision:12 HoldDecision:0 Orchestrator:0 FixedPriority:13 PerCheckout:12 Prerequisite:0 \
        DeadHold:0:DeadHold SuppressedDisk:13:DeadHold ExhaustionOnly:13:DeadHold; do
        IFS=: read -r cfg expected module <<< "$row"
        code=0
        started=$SECONDS
        java -Xmx512m -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers 1 -fp 0 -seed 0 \
            -metadir "$meta/$cfg" -config "$cfg.cfg" "${module:-Orchestrator}.tla" > "$meta/$cfg.txt" 2>&1 || code=$?
        echo "$cfg: exit $code, expected $expected, $((SECONDS - started))s"
        if [ "$code" != "$expected" ]; then
            cat "$meta/$cfg.txt"
            status=1
        fi
    done
    exit $status

[private]
[doc("Build the test environment of this repository. graphql_core stays below 3.3: graphql-core 3.3 refuses the schema that GitHub publishes and scripts/tests/github_api.py serves (Interface field Node.id is not deprecated, so implementation field Project.id must not be deprecated). Remove the bound when scripts/tests/github/schema.graphql passes that validation.")]
_prepare-test:
    @test -x .venv/bin/python || uv venv --clear --python 3.14 .venv
    @uv pip install --python .venv/bin/python pytest pyyaml "{{ graphql_core }}" "pydantic>=2" tomlkit ./spec-kit/structured
    @cd spec-kit/workflows/formal && lake build --quiet flow flow-fixture

[doc("Run the tests of the shared Python environment of the host projects, or one exact case.")]
test-production-python case="":
    @PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD/scripts/tests" ai-test-focus --runner pytest --file scripts/tests/test_production_python.py {{if case == "" { "" } else { "--case " + quote(case) }}} --timeout "${AI_REVIEW_CI_LOCAL_BUDGET:-60}"

[doc("Run one Python test file or exact pytest case in the prepared environment.")]
test-file file case="":
    @PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD/scripts/tests:$PWD/spec-kit/structured/src" ai-test-focus --runner pytest --file {{quote(file)}} {{if case == "" { "" } else { "--case " + quote(case) }}} --timeout "${AI_REVIEW_CI_LOCAL_BUDGET:-60}"

rack_test_modules := "rack_home_clean test_orchestrator_permissions test_production_python_service test_searxng_measure test_systemic_operational"

[doc("Run on rack the tests that need its rootless Docker service, its OpenCode or its SearXNG settings, which the hosted runner lacks.")]
test-rack:
    cd "{{ justfile_directory() }}/scripts/tests" && uv run --with pyyaml --with "{{ graphql_core }}" python -m unittest -v {{ rack_test_modules }}

[doc("Print the test modules that the daily hosted run divides among its jobs: every one that test-rack does not hold.")]
[private]
_hosted-test-modules:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}/scripts/tests"
    ls test_*.py | sed 's/\.py$//' | grep -vxF "$(printf '%s\n' {{ rack_test_modules }})"

[doc("Check the disk measurement and the walk of a disk-repair run.")]
test-disk-repair case="":
    cd "{{ repo }}/scripts" && uv run --project . python tests/test_disk_repair.py {{ case }}

[doc("Check the urgent x important boxing of measured work items.")]
test-urgency-boxes case="":
    @timeout --signal=TERM --kill-after=5s 60s python3 "{{ justfile_directory() }}/scripts/tests/test_urgency_boxes.py" {{ case }}

[doc("Check that reclaim removes only worktrees that are clean, pushed and have no open run.")]
test-reclaim case="":
    @timeout --signal=TERM --kill-after=5s 60s uv run --with pyyaml python "{{ justfile_directory() }}/scripts/tests/test_reclaim.py" {{ case }}

[doc("Check the Lean reduction guard of a proof run against its fixture project.")]
test-lean-reduction:
    cd "{{ repo }}/scripts" && uv run --project . python tests/test_lean_reduction.py

[doc("Check that a premise is accepted only with a quote in its source or a certificate that reproduces.")]
test-research-premises:
    cd "{{ repo }}/scripts" && uv run --project . python tests/test_research_premises.py

[doc("Measure each enabled general SearXNG engine, and each named candidate engine, for the three ordinary queries.")]
searxng-measure *engines:
    "{{ repo }}/scripts/searxng-measure" {{ engines }}

[doc("Check the measurement of SearXNG engines against recorded responses of the instance on rack.")]
test-searxng-measure case="":
    python3 "{{ repo }}/scripts/tests/test_searxng_measure.py" {{ case }}

[doc("Validate shared Spec Kit workflow definitions with the native parser.")]
[private]
test-speckit-flow:
    python3 "{{ repo }}/spec-kit/workflows/test_owner_sdd.py"

[doc("Install the current OpenCode plugin packages with Bun.")]
[private]
install-plugins: install-rate-limit-fallback
    @bun add --cwd {{ opencode_dir }} opencode-pty@latest @hueyexe/opencode-ensemble@latest context-mode@latest

[private]
_link-opencode-home:
    #!/usr/bin/env bash
    set -euo pipefail
    test -d "{{ opencode_dir }}"
    mkdir -p "{{ home }}/.config"
    config="{{ opencode_home }}"
    state_source="$config"
    if [[ -e "$config" && ! -L "$config" ]]; then
        backup=$(mktemp -d "$config.bak.XXXXXXXX")
        mv -- "$config" "$backup/opencode"
        printf 'Preserved previous OpenCode configuration at %s\n' "$backup/opencode"
        state_source="$backup/opencode"
    fi
    ln -snfT "{{ opencode_dir }}" "$config"
    printf 'Ensemble state source: %s\n' "$state_source"
    just --justfile {{ justfile() }} _install-opencode-ensemble-state "$state_source"

[positional-arguments]
[private]
_install-opencode-ensemble-state source_home:
    #!/usr/bin/env python3
    from __future__ import annotations
    import os
    import sqlite3
    import sys
    import tempfile
    from contextlib import closing
    from pathlib import Path

    config = Path.home() / ".config" / "opencode"
    local_state = Path.home() / ".local" / "state" / "opencode"
    source_dir = Path(sys.argv[1])
    source_db = source_dir / "ensemble.db"
    local_db = local_state / "ensemble.db"
    schema_sql = (
        "SELECT type, name, tbl_name, sql FROM sqlite_master ORDER BY type, name"
    )
    local_state.mkdir(parents=True, exist_ok=True)

    if local_db.exists():
        with closing(sqlite3.connect(local_db)) as current:
            assert current.execute("PRAGMA quick_check").fetchone()[0] == "ok", local_db
    elif source_db.is_file():
        with tempfile.TemporaryDirectory(dir=local_state) as staging:
            copied_db = Path(staging) / "ensemble.db"
            with closing(sqlite3.connect(source_db)) as source:
                schema = source.execute(schema_sql).fetchall()
                with closing(sqlite3.connect(copied_db)) as copied:
                    source.backup(copied)
                    copied.commit()
            with closing(sqlite3.connect(copied_db)) as reopened:
                assert reopened.execute("PRAGMA quick_check").fetchone()[0] == "ok", copied_db
                assert reopened.execute(schema_sql).fetchall() == schema, source_db
            os.replace(copied_db, local_db)

    for suffix in ("ensemble.db", "ensemble.db-wal", "ensemble.db-shm"):
        entry = config / suffix
        if entry.is_dir() and not entry.is_symlink():
            raise ValueError(f"Directory occupies {entry}")
        if entry.exists() or entry.is_symlink():
            entry.unlink()
        entry.symlink_to(local_state / suffix)
        assert entry.resolve() == local_state / suffix, entry
        print(f"{entry} -> {local_state / suffix}")

[private]
install-rate-limit-fallback: _link-opencode-home
    @bun add --cwd {{ opencode_dir }} opencode-runtime-fallback@0.3.1
    @ln -snfT "{{ opencode_dir }}/configs/rate-limit-fallback.json" "{{ opencode_home }}/opencode-fallback.json"

[doc("Sync MCP server definitions into each configured harness.")]
[private]
sync-mcp-configs *args:
    @cd {{ repo }} && uv run --script mcp/sync_mcp_configs.py {{ args }}

[doc("Update shell rc files (internal recipe)")]
_update-shell-rc:
    #!/usr/bin/env python3
    from pathlib import Path
    import re

    old_gemini_pattern = re.compile(
        r"\n# System prompt override for Gemini CLI\n"
        r"export GEMINI_SYSTEM_MD=.*\n?",
        re.MULTILINE,
    )
    tmux_marker = "# Tmux agent session resurrection aliases"
    tmux_block = (
        f"\n{tmux_marker}\n"
        "alias tmux-resurrect='tmr'\n"
    )
    tmux_pattern = re.compile(
        r"\n# Tmux agent session resurrection aliases\n"
        r"(?:alias (?:tmux-resurrect|tmr)=.*\n?)+",
        re.MULTILINE,
    )
    for rc_name in (".bashrc", ".zshrc"):
        rc_path = Path.home() / rc_name
        text = rc_path.read_text() if rc_path.exists() else ""
        text = old_gemini_pattern.sub("\n", text)
        if tmux_marker in text:
            text = tmux_pattern.sub(tmux_block, text, count=1)
        else:
            text = text.rstrip("\n") + tmux_block
        rc_path.write_text(text.rstrip("\n") + "\n")


[private]
create-sandbox:
    @{{ repo }}/scripts/scaffold-sandbox.sh


[private]
reset-sandbox:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "Resetting /var/sandbox/execa/..."
    if [[ -d /var/sandbox/execa ]]; then
        find /var/sandbox/execa -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    fi
    {{ repo }}/scripts/scaffold-sandbox.sh

[doc("Build the full OpenCode pipeline in canonical order.")]
[private]
build: build-config build-agents

[doc("Build only the compiled OpenCode config pipeline.")]
[private]
build-config:
    @just --justfile {{ justfile() }} _build-opencode-config-compile

[doc("Validate manually managed OpenCode agent markdown files.")]
[private]
build-agents:
    @just --justfile {{ justfile() }} _validate-opencode-agents

[private]
_build-opencode-config-compile:
    @cd {{ repo }}/opencode && uv run --project "{{ opencode_dir }}" python scripts/build_config.py

[private]
_validate-opencode-agents:
    #!/usr/bin/env python3
    from pathlib import Path
    import re
    import yaml

    agents_dir = Path("{{ opencode_dir }}") / "agents"
    agent_files = sorted(agents_dir.glob("*.md"))
    assert agent_files, f"no agent markdown files found in {agents_dir}"
    legacy_keys = {"name", "permission", "tools", "prompt", "disable", "maxSteps", "temperature", "top_p"}
    for path in agent_files:
        text = path.read_text()
        match = re.match(r"^---\n(.*?)\n---\n", text, re.DOTALL)
        assert match, f"missing YAML frontmatter: {path}"
        frontmatter = yaml.safe_load(match.group(1))
        assert isinstance(frontmatter, dict), f"frontmatter must be a mapping: {path}"
        stale = sorted(legacy_keys & set(frontmatter))
        assert not stale, f"deprecated V1 frontmatter keys {stale} in {path}"
        assert frontmatter.get("description"), f"missing agent description: {path}"
        assert frontmatter.get("mode") in {"primary", "subagent", "all"}, f"invalid or missing mode: {path}"
        perms = frontmatter.get("permissions")
        assert isinstance(perms, list) and perms, f"native V2 permissions list required: {path}"
        for rule in perms:
            assert isinstance(rule, dict) and {"action", "resource", "effect"} <= set(rule), f"invalid permission rule in {path}: {rule}"
    print(f"validated {len(agent_files)} manually managed OpenCode agent files")

[private]
providers-validate provider="":
    #!/usr/bin/env bash
    set -euo pipefail
    cd {{ opencode_dir }}
    if [[ -n "{{ provider }}" ]]; then
        uv run --project "{{ opencode_dir }}" python scripts/build_config.py --validate-only --strict --provider {{ provider }}
    else
        uv run --project "{{ opencode_dir }}" python scripts/build_config.py --validate-only --strict
    fi

[doc("Show provider partition diagnostics for one provider without failing.")]
[private]
providers-debug provider:
    @cd {{ opencode_dir }} && uv run --project "{{ opencode_dir }}" python scripts/build_config.py --validate-only --provider {{ provider }}


[doc("Count tokens in any file using tiktoken (cl100k_base).")]
[private]
count-tokens file:
    @uvx --with tiktoken python -c 'import sys, tiktoken; from pathlib import Path; path = Path(sys.argv[1]); text = path.read_text(); count = len(tiktoken.get_encoding("cl100k_base").encode(text)); print(f"{path}: {count} tokens")' {{ file }}


[doc("Python Linting (ruff check)")]
[private]
lint-python *args:
    uvx ruff check --config ~/ai-review-ci/tool-configs/ruff-global.toml {{ if args == "" { "scripts hooks mcp opencode/scripts" } else { args } }}

[doc("Python Formatting (ruff format)")]
[private]
fmt-python *args:
    uvx ruff format {{ args }}

[doc("Python Type Checking (mypy)")]
[private]
mypy *args:
    uvx mypy {{ if args == "" { "scripts hooks mcp" } else { args } }}

[doc("JS/TS Linting (eslint)")]
[private]
lint-js *args:
    @just -f ~/ai-review-ci/justfiles/bun.just -d . _eslint-deps
    @~/ai-review-ci/scripts/run-eslint-batched.sh ~/ai-review-ci/tool-configs/node_modules/.bin/eslint ~/ai-review-ci/tool-configs/eslint.config.js {{ if args == "" { "scripts opencode/scripts" } else { args } }}

[doc("JS/TS Formatting (prettier)")]
[private]
fmt-js *args:
    npx prettier --write {{ args }}


[private]
broken-symlinks:
    #!/usr/bin/env bash
    set -euo pipefail

    skip_dirs=(
        "node_modules"
        "__pycache__"
        ".git"
        ".cache"
        ".npm"
        ".yarn"
        ".pnpm-store"
        ".venv"
        "venv"
        ".conda"
        ".local/share/virtualenvs"
        ".cargo"
        "target"
        "build"
        "dist"
        ".next"
        ".nuxt"
        ".turbo"
        ".swc"
        ".eslintcache"
        ".pytest_cache"
        ".mypy_cache"
        ".ruff_cache"
        ".coverage"
        "htmlcov"
        ".tox"
        ".eggs"
        "*.egg-info"
        ".sass-cache"
        ".DS_Store"
        "Thumbs.db"
        ".idea"
        ".vscode"
        ".vs"
        "logs"
        "tmp"
        "temp"
        ".tmp"
        ".temp"
        ".babel-cache"
        ".parcel-cache"
        ".vercel"
        ".netlify"
        ".firebase"
        ".amplify"
        ".serverless"
        ".wrangler"
        ".deno"
        ".bun"
        ".nx"
        ".turbo"
        "Trash"
        ".Trash"
        ".local/share/Trash"
    )

    prune_expr=""
    for dir in "${skip_dirs[@]}"; do
        prune_expr="$prune_expr -name '$dir' -prune -o"
    done

    eval "find ~ $prune_expr -type l" 2>/dev/null | while read -r link; do
        if [ ! -e "$link" ]; then
            target=$(readlink "$link")
            printf "BROKEN: %s -> %s\n" "$link" "$target"
        fi
    done | sort

[private]
check-plan-task-dirs:
    #!/usr/bin/env bash
    set -euo pipefail
    bad="$(git ls-files --cached --others --exclude-standard | { grep -E '(^|/)plans/[^/]+/tasks/' || true; })"
    [[ -z "$bad" ]] || { echo "plan-level task directory (tasks belong under a phase):" >&2; echo "$bad" >&2; exit 1; }

[doc("Check markdown files for broken local file references.")]
[private]
check-skill-wikilinks:
    #!/usr/bin/env bash
    set -euo pipefail

    for skill in "{{ skills_dir }}"/*; do
        if [[ -L "$skill" && ! -f "$skill/SKILL.md" ]]; then
            printf 'Missing linked skill entrypoint: %s/SKILL.md\n' "$skill" >&2
            exit 1
        fi
    done

    vault="$(mktemp -d)"
    trap 'rm -rf "$vault"' EXIT
    rsync -aL --delete --exclude '.git' --exclude '.venv' "{{ skills_dir }}/" "$vault/skills/"

    mapfile -d '' skill_files < <(find "$vault/skills" -type f -name SKILL.md -print0)
    ((${#skill_files[@]} > 0))
    lychee --offline --no-progress --include-wikilinks \
        --base-url "$vault/skills" --fallback-extensions md \
        --include '/SKILL' "${skill_files[@]}"

[doc("Validate each installed skill with the official Agent Skills validator at a pinned revision.")]
[private]
check-skill-frontmatter:
    #!/usr/bin/env bash
    set -euo pipefail
    exempt="reading-transcripts design-taste-frontend"
    uvx --from "git+https://github.com/agentskills/agentskills@83021e2be457a9b6679148719c1f6074f0ad975e#subdirectory=skills-ref" \
        python -I -c '
    import sys
    from pathlib import Path
    from skills_ref import validate
    exempt = set(sys.argv[2].split())
    failed = False
    for skill in sorted(Path(sys.argv[1]).iterdir()):
        if not (skill / "SKILL.md").is_file():
            continue
        for message in validate(skill):
            print(skill.name + ": " + message)
            failed = failed or skill.name not in exempt
    sys.exit(1 if failed else 0)
    ' "{{ skills_dir }}" "$exempt"

[private]
check-markdown *args:
    #!/usr/bin/env bash
    set -euo pipefail

    repo_root="$(git rev-parse --show-toplevel)"
    markdown_files=()

    collect_tracked_markdown() {
        mapfile -d '' markdown_files < <(
            git -C "$repo_root" ls-files -z -- '*.md' '*.markdown' '*.mdx'
        )
    }

    collect_path_markdown() {
        local input="$1"

        if [[ -d "$input" ]]; then
            while IFS= read -r -d '' path; do
                markdown_files+=("$path")
            done < <(
                find "$input" -type f \
                    \( -name '*.md' -o -name '*.markdown' -o -name '*.mdx' \) \
                    -print0
            )
        else
            markdown_files+=("$input")
        fi
    }

    if [[ -z "{{ args }}" ]]; then
        collect_tracked_markdown
    else
        for input in {{ args }}; do
            collect_path_markdown "$input"
        done
    fi

    ((${#markdown_files[@]} > 0))
    lychee --offline --no-progress --root-dir "$repo_root" "${markdown_files[@]}"

[doc("Run the skill CLI test file or one exact case in it.")]
test-skill-cli case="":
    @uv run --project {{quote(skill_cli_dir)}} --with pytest sh -c 'exec ai-test-focus --runner pytest --python "$(command -v python)" "$@"' sh --file {{quote(skill_cli_dir / "tests/test_cli.py")}} {{if case == "" { "" } else { "--case " + quote(case) }}}

[doc("Refresh CC Safety Net rulebooks and feedback from the current skills.")]
install-safety-net:
    @python3 {{quote(justfile_directory() / "hooks/safety_net.py")}}

[doc("Build the native Stop and answer command with its Lean proofs.")]
build-stop:
    @(cd {{quote(justfile_directory() / "spec-kit/workflows/formal")}} && lake build --quiet stop stop-check flow)

[doc("Register the harness hooks. Use --stop-only to update only the two Stop commands.")]
install-hooks scope="": build-stop
    @python3 {{quote(justfile_directory() / "hooks/install-just-privacy.py")}} {{if scope == "" { "" } else { quote(scope) }}}

[doc("Run the Stop program through its cases, or through one case by name.")]
test-stop-hooks case="": build-stop
    @{{quote(justfile_directory() / "spec-kit/workflows/formal/.lake/build/bin/stop-check")}} {{quote(justfile_directory() / "spec-kit/workflows/formal/.lake/build/bin/stop")}} {{if case == "" { "" } else { quote(case) }}}

[doc("Run the workflow program through its cases, or through one case by name.")]
test-flow-cases case="":
    @(cd {{quote(justfile_directory() / "spec-kit/workflows/formal")}} && lake build --quiet flow policy flow-check)
    @bun install --cwd {{quote(justfile_directory() / "spec-kit/workflows/clerk")}} --frozen-lockfile --ignore-scripts > /dev/null
    @{{quote(justfile_directory() / "spec-kit/workflows/formal/.lake/build/bin/flow-check")}} {{quote(justfile_directory())}} {{if case == "" { "" } else { quote(case) }}}

[doc("Run the command time limit test file or one exact case in it.")]
test-command-limit case="":
    @timeout --kill-after=5s 60s python3 {{quote(justfile_directory() / "scripts/tests/test_command_limit.py")}} {{if case == "" { "" } else { quote("CommandLimitTest." + case) }}}

[doc("Run the AGY run_command timeout hook test file or one exact case in it.")]
test-agy-command-timeout case="":
    @timeout --kill-after=5s 60s python3 {{quote(justfile_directory() / "scripts/tests/test_agy_command_timeout.py")}} {{if case == "" { "" } else { quote("AgyCommandTimeoutTest." + case) }}}

[doc("Push the named local commits onto origin/main from a temporary clean worktree, when uncommitted changes of other agents block a merge in this checkout.")]
push-commits +commits:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ repo }}"
    git fetch -q origin
    tree=$(mktemp -d "$HOME/.local/state/ai-push-XXXXXX")
    git worktree add -q --detach "$tree" origin/main
    git -C "$tree" cherry-pick {{ commits }}
    git -C "$tree" push origin HEAD:main
    trash "$tree"
    git worktree prune

[doc("Check which projects openmath-disk-due names for a disk-repair pass, from one lane snapshot.")]
test-openmath-disk-due case="":
    cd "{{ repo }}/scripts" && python3 tests/test_openmath_disk_due.py {{ case }}
