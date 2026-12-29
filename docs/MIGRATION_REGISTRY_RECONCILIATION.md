# TIMOVO migration registry reconciliation

**Read-only inventory date:** 29 December 2026  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Repository commit inspected:** `34c7d002db6fc8b132cbdfa5a020a494aa2ed383`

## Inventory summary

- Hosted registry: **310** applied migration records; latest version `20261223065554`.
- Repository: **212** SQL migration files, **194** unique local version values, and **13** duplicate-version groups.
- Normalized migration-name matches: **178**. Matching strips an optional leading 14-digit timestamp from the hosted migration name. These are name matches only; SQL equivalence still requires content/effect verification.
- Local migration names not found in the hosted registry after normalization: **34**. These are unresolved, not automatically safe to apply.
- Hosted migration names with no same-named local file after normalization: **132**. The repository is not a complete one-to-one copy of the hosted migration history.

**Do not run `supabase db push` or bulk-rename migration versions from this inventory.** Many local files use a different timestamp from the hosted record, and matching names alone cannot establish identical SQL.

## Normalized name matches (mapping only)

| Local file version | Migration name | Hosted applied version | Hosted recorded name |
|---|---|---|---|
| `20261212000800` | `safe_driver_discovery_release` | `20261213222145` | `safe_driver_discovery_release` |
| `20261213000100` | `allow_iphone_heic_document_uploads` | `20261213222147` | `allow_iphone_heic_document_uploads` |
| `20261213000200` | `hybrid_fare_negotiation` | `20261213222813` | `hybrid_fare_negotiation` |
| `20261213223354` | `revoke_public_trigger_function_execution` | `20261213223354` | `revoke_public_trigger_function_execution` |
| `20261213223407` | `index_driver_offer_private_terms_driver_id` | `20261213223407` | `index_driver_offer_private_terms_driver_id` |
| `20261213225222` | `secure_driver_document_administrator_review` | `20261213225222` | `secure_driver_document_administrator_review` |
| `20261213230000` | `enable_vehicle_verification_realtime` | `20261213225602` | `enable_vehicle_verification_realtime` |
| `20261213231500` | `driver_vehicle_access_details` | `20261213225802` | `driver_vehicle_access_details` |
| `20261213232500` | `suspend_driver_after_identity_or_license_rejection` | `20261213225927` | `suspend_driver_after_identity_or_license_rejection` |
| `20261214000500` | `case_insensitive_driver_offer_operating_area` | `20261213230419` | `case_insensitive_driver_offer_operating_area` |
| `20261214001000` | `driver_offline_clears_presence_location` | `20261213231713` | `driver_offline_clears_presence_location` |
| `20261214002500` | `restrict_pending_booking_visibility_to_fully_eligible_drivers` | `20261213232204` | `restrict_pending_booking_visibility_to_fully_eligible_drivers` |
| `20261214004000` | `filter_nearby_driver_discovery_by_vehicle_category` | `20261213232438` | `filter_nearby_driver_discovery_by_vehicle_category` |
| `20261214005000` | `recheck_driver_and_vehicle_eligibility_before_trip_start` | `20261213232629` | `recheck_driver_and_vehicle_eligibility_before_trip_start` |
| `20261214012000` | `harden_driver_fare_offer_submission` | `20261213232922` | `harden_driver_fare_offer_submission` |
| `20261214014500` | `harden_passenger_booking_cancellation_authorization` | `20261213233114` | `harden_passenger_booking_cancellation_authorization` |
| `20261214021000` | `prevent_repeat_vehicle_document_reviews` | `20261213233440` | `prevent_repeat_vehicle_document_reviews` |
| `20261214022000` | `allow_cleanup_of_unrecorded_driver_uploads` | `20261213234047` | `allow_cleanup_of_unrecorded_driver_uploads` |
| `20261214023000` | `require_latest_driver_identity_and_license` | `20261213234210` | `require_latest_driver_identity_and_license` |
| `20261214030000` | `require_latest_vehicle_documents_for_dispatch` | `20261213234354` | `require_latest_vehicle_documents_for_dispatch` |
| `20261214040000` | `add_accident_injury_safety_report_category` | `20261214001306` | `add_accident_injury_safety_report_category` |
| `20261214060000` | `trip_pickup_verification_pin` | `20261214002720` | `trip_pickup_verification_pin` |
| `20261214070000` | `private_trusted_contacts` | `20261214003221` | `private_trusted_contacts` |
| `20261214080000` | `expiring_live_trip_shares` | `20261214004605` | `expiring_live_trip_shares` |
| `20261214090000` | `driver_trip_payment_visibility` | `20261214004946` | `driver_trip_payment_visibility` |
| `20261214100000` | `driver_weekly_goals` | `20261214005639` | `driver_weekly_goals` |
| `20261214110000` | `restore_profile_edits_and_fix_vehicle_storage_policy_recursion` | `20261214021647` | `restore_profile_edits_and_fix_vehicle_storage_policy_recursion` |
| `20261214120000` | `harden_intercity_booking_routes` | `20261214103119` | `harden_intercity_booking_routes` |
| `20261214120000` | `move_vehicle_storage_upload_guard_into_private_schema` | `20261214050349` | `move_vehicle_storage_upload_guard_into_private_schema` |
| `20261214120000` | `prevent_duplicate_open_paystack_attempts` | `20261214073542` | `prevent_duplicate_open_paystack_attempts` |
| `20261214123000` | `route_aware_fare_guidance` | `20261214103259` | `route_aware_fare_guidance` |
| `20261214130000` | `enforce_scheduled_dispatch_window_during_negotiation` | `20261214114430` | `enforce_scheduled_dispatch_window_during_negotiation` |
| `20261214130000` | `fix_refund_selection_after_failed_retry` | `20261214073713` | `fix_refund_selection_after_failed_retry` |
| `20261214130000` | `optimize_verified_driver_discovery_indexes` | `20261214060141` | `optimize_verified_driver_discovery_indexes` |
| `20261214133000` | `index_support_and_refund_foreign_keys` | `20261214123511` | `index_support_and_refund_foreign_keys` |
| `20261214133000` | `require_fresh_driver_presence_for_dispatch` | `20261214114607` | `require_fresh_driver_presence_for_dispatch` |
| `20261214140000` | `remove_duplicate_driver_offer_notifications` | `20261214123622` | `remove_duplicate_driver_offer_notifications` |
| `20261214150000` | `prevent_approval_of_superseded_driver_documents` | `20261214125852` | `prevent_approval_of_superseded_driver_documents` |
| `20261214150000` | `throttle_driver_trip_location_writes` | `20261214060515` | `throttle_driver_trip_location_writes` |
| `20261214160000` | `harden_admin_safety_report_review_concurrency` | `20261214060632` | `harden_admin_safety_report_review_concurrency` |
| `20261214160000` | `queue_refund_for_payment_after_cancellation` | `20261214194327` | `queue_refund_for_payment_after_cancellation` |
| `20261214160000` | `revalidate_driver_eligibility_when_countering_fares` | `20261214133419` | `revalidate_driver_eligibility_when_countering_fares` |
| `20261214170000` | `bound_driver_and_passenger_fares_to_supported_ngn_range` | `20261214061548` | `bound_driver_and_passenger_fares_to_supported_ngn_range` |
| `20261214170000` | `prefer_captured_payment_in_driver_trip_summary` | `20261214133558` | `prefer_captured_payment_in_driver_trip_summary` |
| `20261214180000` | `add_automatic_expiry_for_unassigned_bookings` | `20261214062504` | `add_automatic_expiry_for_unassigned_bookings` |
| `20261214183000` | `timovo_intercity_journey_foundation` | `20261214102322` | `timovo_intercity_journey_foundation` |
| `20261214190000` | `schedule_automatic_pending_booking_expiry` | `20261214062600` | `schedule_automatic_pending_booking_expiry` |
| `20261214200000` | `index_driver_location_write_guard_fk` | `20261214062933` | `index_driver_location_write_guard_fk` |
| `20261214210000` | `restore_authenticated_trip_message_insert_privilege` | `20261214063308` | `restore_authenticated_trip_message_insert_privilege` |
| `20261214220000` | `restrict_trip_message_notification_trigger_function` | `20261214063413` | `restrict_trip_message_notification_trigger_function` |
| `20261214230000` | `allow_users_to_mark_own_notifications_read` | `20261214063538` | `allow_users_to_mark_own_notifications_read` |
| `20261215000000` | `break_circular_booking_vehicle_offer_rls` | `20261214064513` | `break_circular_booking_vehicle_offer_rls` |
| `20261215001000` | `align_weekly_goals_with_driver_account_resolution` | `20261214064716` | `align_weekly_goals_with_driver_account_resolution` |
| `20261215080000` | `restore_authenticated_passenger_booking_insert` | `20261214064154` | `restore_authenticated_passenger_booking_insert` |
| `20261215081000` | `restore_authenticated_active_trip_location_writes` | `20261214064215` | `restore_authenticated_active_trip_location_writes` |
| `20261215082000` | `restore_driver_verification_document_submission_privileges` | `20261214064233` | `restore_driver_verification_document_submission_privileges` |
| `20261215083000` | `restore_driver_registration_and_vehicle_insert_privileges` | `20261214064256` | `restore_driver_registration_and_vehicle_insert_privileges` |
| `20261215100000` | `add_admin_reviewed_trip_refund_requests` | `20261214070833` | `add_admin_reviewed_trip_refund_requests` |
| `20261215101000` | `secure_admin_refund_submission_claim` | `20261214070839` | `secure_admin_refund_submission_claim` |
| `20261215160000` | `recheck_active_trip_before_driver_offers` | `20261214074709` | `recheck_active_trip_before_driver_offers` |
| `20261215161000` | `guard_customer_accept_against_active_driver_trip` | `20261214074715` | `guard_customer_accept_against_active_driver_trip` |
| `20261215170000` | `add_transactional_dispatch_offer_notifications` | `20261214075532` | `add_transactional_dispatch_offer_notifications` |
| `20261215170000` | `notify_driver_offer_negotiation_changes` | `20261214075301` | `notify_driver_offer_negotiation_changes` |
| `20261215171000` | `notify_driver_when_passenger_declines_revised_fare` | `20261214075604` | `notify_driver_when_passenger_declines_revised_fare` |
| `20261215190000` | `create_secure_support_case_center` | `20261214082559` | `create_secure_support_case_center` |
| `20261215193000` | `add_destination_coordinates` | `20261215205442` | `add_destination_coordinates` |
| `20261215195000` | `add_immediate_danger_safety_triage` | `20261214084450` | `add_immediate_danger_safety_triage` |
| `20261215200000` | `disable_online_drivers_with_expired_documents` | `20261214090019` | `disable_online_drivers_with_expired_documents` |
| `20261215201000` | `notify_drivers_when_expiry_forces_offline` | `20261214090101` | `notify_drivers_when_expiry_forces_offline` |
| `20261216000100` | `distinguish_verified_drivers_from_dispatch_ready_offers` | `20261215235346` | `distinguish_verified_drivers_from_dispatch_ready_offers` |
| `20261216042651` | `enforce_driver_set_fares_only` | `20261216042651` | `enforce_driver_set_fares_only` |
| `20261216043026` | `strict_driver_quote_acceptance_and_notifications` | `20261216043026` | `strict_driver_quote_acceptance_and_notifications` |
| `20261216043206` | `driver_quotes_are_single_final_fares` | `20261216043206` | `driver_quotes_are_single_final_fares` |
| `20261216043506` | `customer_decline_driver_offer` | `20261216043506` | `customer_decline_driver_offer` |
| `20261216054500` | `avoid_duplicate_driver_decline_notifications_on_cancel` | `20261216043908` | `avoid_duplicate_driver_decline_notifications_on_cancel` |
| `20261216061000` | `lock_accepted_booking_driver_vehicle_and_fare` | `20261216044008` | `lock_accepted_booking_driver_vehicle_and_fare` |
| `20261220100000` | `normalize_immediate_dispatch_vehicle_categories` | `20261219225110` | `normalize_immediate_dispatch_vehicle_categories` |
| `20261220101000` | `normalize_scheduled_dispatch_vehicle_categories` | `20261219225111` | `normalize_scheduled_dispatch_vehicle_categories` |
| `20261220101500` | `allow_partnership_support_category` | `20261219225112` | `allow_partnership_support_category` |
| `20261220102000` | `accept_partnership_support_cases` | `20261219225114` | `accept_partnership_support_cases` |
| `20261220103000` | `reject_blank_driver_vehicle_arrangement` | `20261219225115` | `reject_blank_driver_vehicle_arrangement` |
| `20261221000100` | `enforce_live_auth_session_for_rls` | `20261221071933` | `enforce_live_auth_session_for_rls` |
| `20261221000200` | `guard_security_definer_rpcs_by_live_session` | `20261221071935` | `guard_security_definer_rpcs_by_live_session` |
| `20261221000300` | `disable_legacy_counteroffer_rpcs` | `20261221071937` | `disable_legacy_counteroffer_rpcs` |
| `20261221090800` | `refund_submission_reconciliation_only` | `20261221090800` | `refund_submission_reconciliation_only` |
| `20261221120729` | `passenger_rewards_disabled_foundation` | `20261221120729` | `passenger_rewards_disabled_foundation` |
| `20261221121055` | `passenger_rewards_ledger_service_role_append_only` | `20261221121055` | `passenger_rewards_ledger_service_role_append_only` |
| `20261221121523` | `passenger_rewards_one_trip_award_per_booking` | `20261221121523` | `passenger_rewards_one_trip_award_per_booking` |
| `20261221122148` | `paystack_refund_reconciliation_snapshot_history` | `20261221122148` | `paystack_refund_reconciliation_snapshot_history` |
| `20261221124102` | `tighten_authenticated_sensitive_table_grants` | `20261221124102` | `tighten_authenticated_sensitive_table_grants` |
| `20261221124141` | `tighten_authenticated_live_data_grants` | `20261221124141` | `tighten_authenticated_live_data_grants` |
| `20261221124221` | `tighten_authenticated_privacy_and_review_grants` | `20261221124221` | `tighten_authenticated_privacy_and_review_grants` |
| `20261221125510` | `restrict_profile_updates_to_editable_columns` | `20261221124511` | `restrict_profile_updates_to_editable_columns` |
| `20261221130000` | `harden_definer_rpc_search_paths` | `20261221100647` | `harden_definer_rpc_search_paths` |
| `20261221130027` | `allow_processed_refund_reconciliation_only` | `20261221130027` | `allow_processed_refund_reconciliation_only` |
| `20261221131000` | `reflect_current_vehicle_documents_in_passenger_trip_details` | `20261221124654` | `reflect_current_vehicle_documents_in_passenger_trip_details` |
| `20261221131515` | `paystack_refund_observation_timestamp` | `20261221131515` | `paystack_refund_observation_timestamp` |
| `20261221150000` | `notify_driver_verification_decisions` | `20261221153720` | `notify_driver_verification_decisions` |
| `20261221170000` | `require_driver_application_rejection_reason` | `20261221154137` | `require_driver_application_rejection_reason` |
| `20261223003041` | `fairfare_vehicle_cost_profiles` | `20261223003041` | `fairfare_vehicle_cost_profiles` |
| `20261223003700` | `fairfare_verified_market_fuel_prices` | `20261223003700` | `fairfare_verified_market_fuel_prices` |
| `20261223003718` | `fairfare_fuel_prices_updated_at` | `20261223003718` | `fairfare_fuel_prices_updated_at` |
| `20261223004055` | `fairfare_active_session_rls` | `20261223004055` | `fairfare_active_session_rls` |
| `20261223004526` | `fairfare_fuel_admin_mfa` | `20261223004526` | `fairfare_fuel_admin_mfa` |
| `20261223005000` | `fairfare_fuel_price_immutable_history` | `20261223004946` | `fairfare_fuel_price_immutable_history` |
| `20261223012500` | `fairfare_route_request_rate_limits` | `20261223012435` | `fairfare_route_request_rate_limits` |
| `20261223013804` | `fairfare_server_issued_quotes` | `20261223013804` | `fairfare_server_issued_quotes` |
| `20261223015100` | `fairfare_quote_enforced_offer_rpc` | `20261223013923` | `fairfare_quote_enforced_offer_rpc` |
| `20261223020500` | `fairfare_secure_quote_store_rpc` | `20261223014117` | `fairfare_secure_quote_store_rpc` |
| `20261223021500` | `require_fairfare_quote_for_driver_offers` | `20261223014233` | `require_fairfare_quote_for_driver_offers` |
| `20261223023000` | `driver_cancellation_protection_review_ledger` | `20261223014423` | `driver_cancellation_protection_review_ledger` |
| `20261223024500` | `driver_payment_dispute_intake` | `20261223014447` | `driver_payment_dispute_intake` |
| `20261223025500` | `admin_mfa_driver_protection_review_workflow` | `20261223015746` | `admin_mfa_driver_protection_review_workflow` |
| `20261223030000` | `store_driver_payment_resolution_reference` | `20261223015752` | `store_driver_payment_resolution_reference` |
| `20261223030500` | `block_paid_dispute_closure_without_payout_ledger` | `20261223015915` | `block_paid_dispute_closure_without_payout_ledger` |
| `20261223031000` | `capture_assigned_driver_cancellation_when_assignment_cleared` | `20261223020018` | `capture_assigned_driver_cancellation_when_assignment_cleared` |
| `20261223031000` | `classify_assigned_trip_cancellation_actor` | `20261223014753` | `classify_assigned_trip_cancellation_actor` |
| `20261223031500` | `classify_driver_cancellation_actor` | `20261223020428` | `classify_driver_cancellation_actor` |
| `20261223032000` | `normalize_driver_cancellation_actor_classification` | `20261223020559` | `normalize_driver_cancellation_actor_classification` |
| `20261223032000` | `require_admin_mfa_for_driver_protection_reviews` | `20261223014854` | `require_admin_mfa_for_driver_protection_reviews` |
| `20261223033000` | `fairfare_driver_declared_traffic_buffers` | `20261223014935` | `fairfare_driver_declared_traffic_buffers` |
| `20261223034500` | `verified_driver_payout_ledger` | `20261223023106` | `verified_driver_payout_ledger` |
| `20261223040000` | `driver_cancellation_compensation_ledger` | `20261223023241` | `driver_cancellation_compensation_ledger` |
| `20261223040347` | `admin_fairfare_readiness_summary` | `20261223040347` | `admin_fairfare_readiness_summary` |
| `20261223040430` | `tighten_fairfare_readiness_cost_profile_checks` | `20261223040430` | `tighten_fairfare_readiness_cost_profile_checks` |
| `20261223040500` | `fairfare_readiness_fuel_coverage_gaps` | `20261223040605` | `fairfare_readiness_fuel_coverage_gaps` |
| `20261223040500` | `fix_declined_compensation_amount` | `20261223023250` | `fix_declined_compensation_amount` |
| `20261223040600` | `remove_legacy_non_mfa_fairfare_fuel_write_policies` | `20261223040852` | `remove_legacy_non_mfa_fairfare_fuel_write_policies` |
| `20261223040700` | `make_fairfare_session_policies_restrictive` | `20261223040907` | `make_fairfare_session_policies_restrictive` |
| `20261223040800` | `restore_mfa_gated_fairfare_fuel_admin_writes` | `20261223040919` | `restore_mfa_gated_fairfare_fuel_admin_writes` |
| `20261223041000` | `admin_list_cancellation_compensations` | `20261223023355` | `admin_list_cancellation_compensations` |
| `20261223043000` | `driver_payout_transfer_tracking` | `20261223023613` | `driver_payout_transfer_tracking` |
| `20261223043500` | `reconcile_reversed_driver_transfers` | `20261223023653` | `reconcile_reversed_driver_transfers` |
| `20261223043500` | `support_case_audit_and_admin_triage` | `20261223043319` | `support_case_audit_and_admin_triage` |
| `20261223043600` | `support_case_admin_activity_timeline` | `20261223043414` | `support_case_admin_activity_timeline` |
| `20261223043700` | `preserve_support_internal_notes_after_admin_deletion` | `20261223043437` | `preserve_support_internal_notes_after_admin_deletion` |
| `20261223043800` | `support_case_high_priority_tier` | `20261223043534` | `support_case_high_priority_tier` |
| `20261223044000` | `admin_list_driver_payout_transfers` | `20261223023729` | `admin_list_driver_payout_transfers` |
| `20261223044810` | `timovo_launch_readiness_snapshot` | `20261223044810` | `timovo_launch_readiness_snapshot` |
| `20261223045000` | `driver_payout_recipient_onboarding` | `20261223024036` | `driver_payout_recipient_onboarding` |
| `20261223045056` | `tighten_launch_readiness_driver_fare_profile_gate` | `20261223045056` | `tighten_launch_readiness_driver_fare_profile_gate` |
| `20261223045500` | `driver_payout_transfer_initiation_claim` | `20261223024103` | `driver_payout_transfer_initiation_claim` |
| `20261223045500` | `fairfare_motorcycle_parcel_cost_components` | `20261223030724` | `fairfare_motorcycle_parcel_cost_components` |
| `20261223050000` | `require_mfa_rpc_for_admin_payout_reads` | `20261223024403` | `require_mfa_rpc_for_admin_payout_reads` |
| `20261223050128` | `enforce_city_service_compliance_at_dispatch` | `20261223050128` | `enforce_city_service_compliance_at_dispatch` |
| `20261223053000` | `motorcycle_parcel_booking_protection` | `20261223025356` | `motorcycle_parcel_booking_protection` |
| `20261223053500` | `motorcycle_parcel_handling_cost` | `20261223025506` | `motorcycle_parcel_handling_cost` |
| `20261223054000` | `validate_nigerian_parcel_recipient_phone` | `20261223025840` | `validate_nigerian_parcel_recipient_phone` |
| `20261223054500` | `match_fairfare_quote_to_booking_service` | `20261223025947` | `match_fairfare_quote_to_booking_service` |
| `20261223055000` | `fairfare_motorcycle_monthly_quota` | `20261223030142` | `fairfare_motorcycle_monthly_quota` |
| `20261223055500` | `require_approved_driver_for_motorcycle_route_quota` | `20261223030230` | `require_approved_driver_for_motorcycle_route_quota` |
| `20261223061000` | `secure_trip_earnings_payout_preparation` | `20261223033141` | `secure_trip_earnings_payout_preparation` |
| `20261223062000` | `reconcile_trip_earnings_payouts` | `20261223033245` | `reconcile_trip_earnings_payouts` |
| `20261223064000` | `admin_trip_earnings_payout_candidates` | `20261223033622` | `admin_trip_earnings_payout_candidates` |
| `20261223065000` | `idempotent_trip_earnings_transfer_webhooks` | `20261223033657` | `idempotent_trip_earnings_transfer_webhooks` |
| `20261223070000` | `bind_fairfare_quote_to_booking_service` | `20261223034422` | `bind_fairfare_quote_to_booking_service` |
| `20261223071000` | `vehicle_access_type_fairfare` | `20261223034645` | `vehicle_access_type_fairfare` |
| `20261223072000` | `tighten_motorcycle_fairfare_readiness` | `20261223041351` | `20261223072000_tighten_motorcycle_fairfare_readiness` |
| `20261223073000` | `require_fare_buffers_in_readiness` | `20261223041616` | `20261223073000_require_fare_buffers_in_readiness` |
| `20261223083000` | `motorcycle_parcel_delivery_tracking_and_recipient_pin` | `20261223042352` | `20261223083000_motorcycle_parcel_delivery_tracking_and_recipient_pin` |
| `20261223083100` | `backfill_motorcycle_parcel_delivery_state` | `20261223042427` | `20261223083100_backfill_motorcycle_parcel_delivery_state` |
| `20261223083200` | `secure_parcel_delivery_pin_generation_and_attempts` | `20261223042452` | `20261223083200_secure_parcel_delivery_pin_generation_and_attempts` |
| `20261223083300` | `persist_parcel_delivery_pin_attempts` | `20261223053120` | `persist_parcel_delivery_pin_attempts` |
| `20261223090000` | `safety_rate_limits_and_area_compliance_register` | `20261223042642` | `20261223090000_safety_rate_limits_and_area_compliance_register` |
| `20261223090100` | `validate_all_service_area_compliance_statuses` | `20261223042740` | `20261223090100_validate_all_service_area_compliance_statuses` |
| `20261223091000` | `driver_earnings_statement_read_model` | `20261223053542` | `driver_earnings_statement_read_model` |
| `20261223100000` | `driver_local_demand_pulse` | `20261223053912` | `driver_local_demand_pulse` |
| `20261223103000` | `passenger_rewards_summary_read_model` | `20261223054107` | `passenger_rewards_summary_read_model` |
| `20261223110000` | `private_parcel_delivery_evidence` | `20261223054348` | `private_parcel_delivery_evidence` |
| `20261223111000` | `fix_parcel_evidence_metadata_insert_policy` | `20261223054410` | `fix_parcel_evidence_metadata_insert_policy` |
| `20261223120000` | `structured_parcel_claims` | `20261223054817` | `structured_parcel_claims` |
| `20261223121000` | `revoke_direct_parcel_claim_writes` | `20261223054906` | `revoke_direct_parcel_claim_writes` |
| `20261223122000` | `align_parcel_claims_to_delivery_lifecycle` | `20261223055337` | `align_parcel_claims_to_delivery_lifecycle` |
| `20261223130000` | `admin_safety_triage_acknowledgement` | `20261223055743` | `admin_safety_triage_acknowledgement` |
| `20261223140000` | `reliable_compliant_scheduled_dispatch_notifications` | `20261223065121` | `reliable_compliant_scheduled_dispatch_notifications` |
| `20261223141000` | `scheduled_trip_participant_reminders` | `20261223065248` | `scheduled_trip_participant_reminders` |
| `20261223142000` | `lock_scheduled_trip_reminder_runs` | `20261223065411` | `lock_scheduled_trip_reminder_runs` |
| `20261223143000` | `improve_scheduled_reminder_reliability` | `20261223065554` | `improve_scheduled_reminder_reliability` |

## Local migration names not found in the hosted registry

- `20261214015500_clear_driver_presence_when_unavailable.sql`
- `20261214140000_enforce_one_active_trip_per_driver.sql`
- `20261214140000_restrict_internal_verification_helpers.sql`
- `20261214141000_withdraw_offers_when_driver_unavailable.sql`
- `20261214150000_exclude_busy_drivers_from_nearby_matching.sql`
- `20261215084000_align_driver_fare_offer_identity_with_registered_driver.sql`
- `20261215150000_add_booking_pickup_coordinates.sql`
- `20261215180000_validate_trip_chat_message_length.sql`
- `20261223112000_allow_cleanup_of_unrecorded_parcel_evidence.sql`
- `20261223150000_passenger_vehicle_approval_gate.sql`
- `20261223160000_evidence_based_trip_no_show_disputes.sql`
- `20261223170000_advanced_platform_foundations.sql`
- `20261223180000_optimize_auth_rls_initplans.sql`
- `20261228190000_per_market_operational_readiness_detail.sql`
- `20261228193000_scope_motorcycle_pilot_readiness_to_first_market.sql`
- `20261228200000_require_core_service_controls_approval.sql`
- `20261229050400_block_expired_service_compliance_evidence.sql`
- `20261229060000_validate_service_compliance_expiry_on_write.sql`
- `20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql`
- `20261229080000_require_mfa_for_direct_payout_transfer_reads.sql`
- `20261229090000_require_mfa_for_direct_payment_dispute_reads.sql`
- `20261229100000_require_active_session_for_compensation_reads.sql`
- `20261229110000_secure_refund_request_reads_and_audit.sql`
- `20261229120000_guard_payout_transfer_status_transitions.sql`
- `20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql`
- `20261229140000_require_complete_trip_payout_snapshots.sql`
- `20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql`
- `20261229160000_revalidate_payout_before_transfer_claim.sql`
- `20261229170000_require_active_session_for_refund_rpcs.sql`
- `20261229180000_serialize_refund_submission_with_payout_claim.sql`
- `20261229190000_require_current_documents_before_driver_online.sql`
- `20261229200000_require_current_service_area_compliance_before_trip_start.sql`
- `20261229200100_serialize_safety_document_submission_with_dispatch.sql`
- `20261229210000_prevent_superseded_vehicle_safety_document_approval.sql`

## Duplicate local version groups

- `20261214120000`: `harden_intercity_booking_routes`, `move_vehicle_storage_upload_guard_into_private_schema`, `prevent_duplicate_open_paystack_attempts`
- `20261214130000`: `enforce_scheduled_dispatch_window_during_negotiation`, `fix_refund_selection_after_failed_retry`, `optimize_verified_driver_discovery_indexes`
- `20261214133000`: `index_support_and_refund_foreign_keys`, `require_fresh_driver_presence_for_dispatch`
- `20261214140000`: `enforce_one_active_trip_per_driver`, `remove_duplicate_driver_offer_notifications`, `restrict_internal_verification_helpers`
- `20261214150000`: `exclude_busy_drivers_from_nearby_matching`, `prevent_approval_of_superseded_driver_documents`, `throttle_driver_trip_location_writes`
- `20261214160000`: `harden_admin_safety_report_review_concurrency`, `queue_refund_for_payment_after_cancellation`, `revalidate_driver_eligibility_when_countering_fares`
- `20261214170000`: `bound_driver_and_passenger_fares_to_supported_ngn_range`, `prefer_captured_payment_in_driver_trip_summary`
- `20261215170000`: `add_transactional_dispatch_offer_notifications`, `notify_driver_offer_negotiation_changes`
- `20261223031000`: `capture_assigned_driver_cancellation_when_assignment_cleared`, `classify_assigned_trip_cancellation_actor`
- `20261223032000`: `normalize_driver_cancellation_actor_classification`, `require_admin_mfa_for_driver_protection_reviews`
- `20261223040500`: `fairfare_readiness_fuel_coverage_gaps`, `fix_declined_compensation_amount`
- `20261223043500`: `reconcile_reversed_driver_transfers`, `support_case_audit_and_admin_triage`
- `20261223045500`: `driver_payout_transfer_initiation_claim`, `fairfare_motorcycle_parcel_cost_components`

## Required reconciliation method

1. For each normalized name match, compare local SQL with the deployed schema effects and, where available, the original migration artifact. Do not treat matching names as proof of identical SQL.
2. For each unresolved local file, inspect its objects, function definitions, triggers, policies, constraints and data backfills against the live schema. Mark it as already represented, partially represented, genuinely pending, superseded, or unsafe to replay.
3. For each remote-only migration, recover its source or document the schema effect in a schema-only baseline. Never infer its effect from the name alone.
4. Resolve the duplicate local version groups in an isolated Supabase migration environment only after effect mapping is complete. Preserve the production registry; do not rewrite it to fit the repository.
5. Build and test a schema-only baseline plus explicitly pending migrations in a disposable Supabase environment before seeking production approval.

No production migration, schema write, row mutation, function replacement or deployment was performed during this inventory.
