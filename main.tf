resource "castai_gke_cluster" "castai_cluster" {
  project_id                 = var.project_id
  location                   = var.gke_cluster_location
  name                       = var.gke_cluster_name
  delete_nodes_on_disconnect = var.delete_nodes_on_disconnect
  credentials_json           = var.gke_credentials

  target_service_account_email = var.target_service_account_email
  castai_service_account_email = var.castai_service_account_email
}

resource "castai_node_configuration" "this" {
  for_each = { for k, v in var.node_configurations : k => v }

  cluster_id = castai_gke_cluster.castai_cluster.id

  name              = try(each.value.name, each.key)
  disk_cpu_ratio    = try(each.value.disk_cpu_ratio, 0)
  drain_timeout_sec = try(each.value.drain_timeout_sec, 0)
  min_disk_size     = try(each.value.min_disk_size, 100)
  subnets           = try(each.value.subnets, null)
  ssh_public_key    = try(each.value.ssh_public_key, null)
  image             = try(each.value.image, null)
  tags              = try(each.value.tags, {})
  init_script       = try(each.value.init_script, null)

  gke {
    max_pods_per_node               = try(each.value.max_pods_per_node, 110)
    network_tags                    = try(each.value.network_tags, null)
    disk_type                       = try(each.value.disk_type, null)
    use_ephemeral_storage_local_ssd = try(each.value.use_ephemeral_storage_local_ssd, null)
    on_host_maintenance             = try(each.value.on_host_maintenance, null)
    dynamic "secondary_ip_range" {
      for_each = lookup(each.value, "secondary_ip_range", null) != null ? [each.value.secondary_ip_range] : []
      content {
        range_name = secondary_ip_range.value.range_name
      }
    }
    dynamic "loadbalancers" {
      for_each = flatten([lookup(each.value, "loadbalancers", [])])
      content {
        dynamic "target_backend_pools" {
          for_each = flatten([lookup(loadbalancers.value, "target_backend_pools", [])])

          content {
            name = try(target_backend_pools.value.name, null)
          }
        }
        dynamic "unmanaged_instance_groups" {
          for_each = flatten([lookup(loadbalancers.value, "unmanaged_instance_groups", [])])

          content {
            name = try(unmanaged_instance_groups.value.name, null)
            zone = try(unmanaged_instance_groups.value.zone, null)
          }
        }
      }
    }
  }
}

resource "castai_node_configuration_default" "this" {
  count = var.set_default_node_configuration ? 1 : 0

  cluster_id       = castai_gke_cluster.castai_cluster.id
  configuration_id = (var.default_node_configuration_name == null ? "" : var.default_node_configuration_name) != "" ? castai_node_configuration.this[(var.default_node_configuration_name == null ? "" : var.default_node_configuration_name)].id : (var.default_node_configuration == null ? "" : var.default_node_configuration)
}

resource "castai_node_template" "this" {
  for_each = { for k, v in var.node_templates : k => v }

  cluster_id = castai_gke_cluster.castai_cluster.id

  name                                          = try(each.value.name, each.key)
  configuration_id                              = try(each.value.configuration_name, null) != null ? castai_node_configuration.this[each.value.configuration_name].id : try(each.value.configuration_id, null)
  is_default                                    = try(each.value.is_default, false)
  is_enabled                                    = try(each.value.is_enabled, true)
  should_taint                                  = try(each.value.should_taint, true)
  clm_enabled                                   = try(each.value.clm_enabled, false)
  clm_networking_mode                           = try(each.value.clm_networking_mode, null)
  custom_instances_enabled                      = try(each.value.custom_instances_enabled, false)
  custom_instances_with_extended_memory_enabled = try(each.value.custom_instances_with_extended_memory_enabled, false)

  custom_labels = try(each.value.custom_labels, {})

  dynamic "custom_taints" {
    for_each = flatten([lookup(each.value, "custom_taints", [])])

    content {
      key    = try(custom_taints.value.key, null)
      value  = try(custom_taints.value.value, null)
      effect = try(custom_taints.value.effect, null)
    }
  }

  edge_location_ids = try(each.value.edge_location_ids, null)

  dynamic "constraints" {
    for_each = [for constraints in flatten([lookup(each.value, "constraints", [])]) : constraints if constraints != null]

    content {
      compute_optimized                             = try(constraints.value.compute_optimized, null)
      storage_optimized                             = try(constraints.value.storage_optimized, null)
      compute_optimized_state                       = try(constraints.value.compute_optimized_state, "")
      storage_optimized_state                       = try(constraints.value.storage_optimized_state, "")
      is_gpu_only                                   = try(constraints.value.is_gpu_only, false)
      spot                                          = try(constraints.value.spot, false)
      on_demand                                     = try(constraints.value.on_demand, null)
      use_spot_fallbacks                            = try(constraints.value.use_spot_fallbacks, false)
      fallback_restore_rate_seconds                 = try(constraints.value.fallback_restore_rate_seconds, null)
      enable_spot_diversity                         = try(constraints.value.enable_spot_diversity, false)
      spot_diversity_price_increase_limit_percent   = try(constraints.value.spot_diversity_price_increase_limit_percent, null)
      spot_reliability_enabled                      = try(constraints.value.spot_reliability_enabled, false)
      spot_reliability_price_increase_limit_percent = try(constraints.value.spot_reliability_price_increase_limit_percent, null)
      spot_interruption_predictions_enabled         = try(constraints.value.spot_interruption_predictions_enabled, false)
      spot_interruption_predictions_type            = try(constraints.value.spot_interruption_predictions_type, null)
      min_cpu                                       = try(constraints.value.min_cpu, null)
      max_cpu                                       = try(constraints.value.max_cpu, null)
      min_memory                                    = try(constraints.value.min_memory, null)
      max_memory                                    = try(constraints.value.max_memory, null)
      architectures                                 = try(constraints.value.architectures, ["amd64"])
      architecture_priority                         = try(constraints.value.architecture_priority, [])
      azs                                           = try(constraints.value.azs, null)
      burstable_instances                           = try(constraints.value.burstable_instances, null)
      customer_specific                             = try(constraints.value.customer_specific, null)
      cpu_manufacturers                             = try(constraints.value.cpu_manufacturers, null)

      dynamic "instance_families" {
        for_each = [for instance_families in flatten([lookup(constraints.value, "instance_families", [])]) : instance_families if instance_families != null]

        content {
          include = try(instance_families.value.include, [])
          exclude = try(instance_families.value.exclude, [])
        }
      }

      dynamic "gpu" {
        for_each = [for gpu in flatten([lookup(constraints.value, "gpu", [])]) : gpu if gpu != null]

        content {
          manufacturers = try(gpu.value.manufacturers, [])
          include_names = try(gpu.value.include_names, [])
          exclude_names = try(gpu.value.exclude_names, [])
          min_count     = try(gpu.value.min_count, null)
          max_count     = try(gpu.value.max_count, null)
        }
      }

      dynamic "custom_priority" {
        for_each = [for custom_priority in flatten([lookup(constraints.value, "custom_priority", [])]) : custom_priority if custom_priority != null]

        content {
          instance_families = try(custom_priority.value.instance_families, [])
          spot              = try(custom_priority.value.spot, false)
          on_demand         = try(custom_priority.value.on_demand, false)
        }
      }

      dynamic "dedicated_node_affinity" {
        for_each = flatten([lookup(constraints.value, "dedicated_node_affinity", [])])

        content {
          name              = try(dedicated_node_affinity.value.name, null)
          az_name           = try(dedicated_node_affinity.value.az_name, null)
          instance_types    = try(dedicated_node_affinity.value.instance_types, [])
          cpus_per_gpu      = try(dedicated_node_affinity.value.cpus_per_gpu, null)
          max_cpu           = try(dedicated_node_affinity.value.max_cpu, null)
          min_gpus_per_node = try(dedicated_node_affinity.value.min_gpus_per_node, null)

          dynamic "affinity" {
            for_each = flatten([lookup(dedicated_node_affinity.value, "affinity", [])])

            content {
              key      = try(affinity.value.key, null)
              operator = try(affinity.value.operator, null)
              values   = try(affinity.value.values, [])
            }
          }
        }
      }

      dynamic "resource_limits" {
        for_each = [for resource_limits in flatten([lookup(constraints.value, "resource_limits", [])]) : resource_limits if resource_limits != null]

        content {
          cpu_limit_enabled   = try(resource_limits.value.cpu_limit_enabled, false)
          cpu_limit_max_cores = try(resource_limits.value.cpu_limit_max_cores, 0)
        }
      }

      dynamic "gcp" {
        for_each = [for gcp in flatten([lookup(constraints.value, "gcp", [])]) : gcp if gcp != null]

        content {
          capacity_reservation_ids = try(gcp.value.capacity_reservation_ids, null)
        }
      }
    }
  }

  dynamic "gpu" {
    for_each = [for gpu in flatten([lookup(each.value, "gpu", [])]) : gpu if gpu != null]

    content {
      enable_time_sharing            = try(gpu.value.enable_time_sharing, null)
      sharing_strategy               = try(gpu.value.sharing_strategy, null)
      default_shared_clients_per_gpu = try(gpu.value.default_shared_clients_per_gpu, null)
      user_managed_gpu_drivers       = try(gpu.value.user_managed_gpu_drivers, null)

      dynamic "sharing_configuration" {
        for_each = [for sharing_configuration in flatten([lookup(gpu.value, "sharing_configuration", [])]) : sharing_configuration if sharing_configuration != null]

        content {
          gpu_name               = try(sharing_configuration.value.gpu_name, null)
          shared_clients_per_gpu = try(sharing_configuration.value.shared_clients_per_gpu, null)
        }
      }
    }
  }
  depends_on = [
    castai_autoscaler_policies.castai_autoscaler_policies,
    castai_evictor.castai_evictor,
  ]
}

resource "castai_workload_scaling_policy" "this" {
  for_each = { for k, v in var.workload_scaling_policies : k => v }

  name       = try(each.value.name, each.key)
  cluster_id = castai_gke_cluster.castai_cluster.id

  apply_type        = try(each.value.apply_type, "DEFERRED")
  management_option = try(each.value.management_option, "READ_ONLY")

  excluded_containers = try(each.value.excluded_containers, null)

  cpu {
    function = try(each.value.cpu.function, "QUANTILE")
    overhead = try(each.value.cpu.overhead, 0)
    # Deprecated apply_threshold conflicts with apply_threshold_strategy on older providers;
    # omit it when strategy is set so Dynamic/adaptive strategies can be configured.
    apply_threshold          = try(each.value.cpu.apply_threshold_strategy, null) != null ? null : try(each.value.cpu.apply_threshold, 0.1)
    args                     = try(each.value.cpu.args, ["0.8"])
    look_back_period_seconds = try(each.value.cpu.look_back_period_seconds, null)
    # Deprecated min/max conflict with the new constraints block; omit legacy
    # min/max when constraints are supplied so older providers do not fail.
    min = (
      try(each.value.cpu.constraints.min, null) != null ||
      try(each.value.cpu.constraints.max, null) != null
    ) ? null : try(each.value.cpu.min, null)
    max = (
      try(each.value.cpu.constraints.min, null) != null ||
      try(each.value.cpu.constraints.max, null) != null
    ) ? null : try(each.value.cpu.max, null)
    management_option = try(each.value.cpu.management_option, null)

    dynamic "apply_threshold_strategy" {
      for_each = try([each.value.cpu.apply_threshold_strategy], [])
      content {
        type        = try(apply_threshold_strategy.value.type, null)
        percentage  = try(apply_threshold_strategy.value.percentage, null)
        numerator   = try(apply_threshold_strategy.value.numerator, null)
        denominator = try(apply_threshold_strategy.value.denominator, null)
        exponent    = try(apply_threshold_strategy.value.exponent, null)
      }
    }

    dynamic "constraints" {
      for_each = (
        try(each.value.cpu.constraints.min, null) != null ||
        try(each.value.cpu.constraints.max, null) != null
      ) ? [each.value.cpu.constraints] : []
      content {
        dynamic "min" {
          for_each = try([constraints.value.min], [])
          content {
            constant               = try(min.value.constant, null)
            percentage_of_original = try(min.value.percentage_of_original, null)
          }
        }
        dynamic "max" {
          for_each = try([constraints.value.max], [])
          content {
            constant               = try(max.value.constant, null)
            percentage_of_original = try(max.value.percentage_of_original, null)
          }
        }
      }
    }

    dynamic "limit" {
      for_each = try([each.value.cpu.limit], [])
      content {
        type                   = try(limit.value.type, null)
        multiplier             = try(limit.value.multiplier, null)
        only_if_original_exist = try(limit.value.only_if_original_exist, null)
        only_if_original_lower = try(limit.value.only_if_original_lower, null)
      }
    }
  }

  memory {
    function = try(each.value.memory.function, "MAX")
    overhead = try(each.value.memory.overhead, 0.1)
    # Deprecated apply_threshold conflicts with apply_threshold_strategy on older providers;
    # omit it when strategy is set so Dynamic/adaptive strategies can be configured.
    apply_threshold          = try(each.value.memory.apply_threshold_strategy, null) != null ? null : try(each.value.memory.apply_threshold, 0.1)
    args                     = try(each.value.memory.args, null)
    look_back_period_seconds = try(each.value.memory.look_back_period_seconds, null)
    # Deprecated min/max conflict with the new constraints block; omit legacy
    # min/max when constraints are supplied so older providers do not fail.
    min = (
      try(each.value.memory.constraints.min, null) != null ||
      try(each.value.memory.constraints.max, null) != null
    ) ? null : try(each.value.memory.min, null)
    max = (
      try(each.value.memory.constraints.min, null) != null ||
      try(each.value.memory.constraints.max, null) != null
    ) ? null : try(each.value.memory.max, null)
    management_option = try(each.value.memory.management_option, null)

    dynamic "apply_threshold_strategy" {
      for_each = try([each.value.memory.apply_threshold_strategy], [])
      content {
        type        = try(apply_threshold_strategy.value.type, null)
        percentage  = try(apply_threshold_strategy.value.percentage, null)
        numerator   = try(apply_threshold_strategy.value.numerator, null)
        denominator = try(apply_threshold_strategy.value.denominator, null)
        exponent    = try(apply_threshold_strategy.value.exponent, null)
      }
    }

    dynamic "constraints" {
      for_each = (
        try(each.value.memory.constraints.min, null) != null ||
        try(each.value.memory.constraints.max, null) != null
      ) ? [each.value.memory.constraints] : []
      content {
        dynamic "min" {
          for_each = try([constraints.value.min], [])
          content {
            constant               = try(min.value.constant, null)
            percentage_of_original = try(min.value.percentage_of_original, null)
          }
        }
        dynamic "max" {
          for_each = try([constraints.value.max], [])
          content {
            constant               = try(max.value.constant, null)
            percentage_of_original = try(max.value.percentage_of_original, null)
          }
        }
      }
    }

    dynamic "limit" {
      for_each = try([each.value.memory.limit], [])
      content {
        type                   = try(limit.value.type, null)
        multiplier             = try(limit.value.multiplier, null)
        only_if_original_exist = try(limit.value.only_if_original_exist, null)
        only_if_original_lower = try(limit.value.only_if_original_lower, null)
      }
    }
  }

  dynamic "assignment_rules" {
    for_each = try([each.value.assignment_rules], [])
    content {
      dynamic "rules" {
        for_each = try(assignment_rules.value.rules, [])
        content {
          dynamic "namespace" {
            for_each = try([rules.value.namespace], [])
            content {
              names = try(namespace.value.names, null)
            }
          }

          dynamic "workload" {
            for_each = try([rules.value.workload], [])
            content {
              gvk = try(workload.value.gvk, null)

              dynamic "labels_expressions" {
                for_each = try(workload.value.labels_expressions, [])
                content {
                  key      = try(labels_expressions.value.key, null)
                  operator = try(labels_expressions.value.operator, null)
                  values   = try(labels_expressions.value.values, null)
                }
              }
            }
          }
        }
      }
    }
  }

  dynamic "confidence" {
    for_each = try([each.value.confidence], [])
    content {
      threshold = try(confidence.value.threshold, null)
    }
  }

  dynamic "startup" {
    for_each = try([each.value.startup], [])
    content {
      period_seconds = try(startup.value.period_seconds, null)

      dynamic "two_phase_recommendations" {
        for_each = try([startup.value.two_phase_recommendations], [])
        content {
          enabled = try(two_phase_recommendations.value.enabled, null)

          dynamic "requests_on_startup" {
            for_each = try([two_phase_recommendations.value.requests_on_startup], [])
            content {
              cpu_cores  = try(requests_on_startup.value.cpu_cores, null)
              memory_gib = try(requests_on_startup.value.memory_gib, null)
            }
          }
        }
      }
    }
  }

  dynamic "downscaling" {
    for_each = try([each.value.downscaling], [])
    content {
      apply_type = try(downscaling.value.apply_type, null)
    }
  }

  dynamic "memory_event" {
    for_each = try([each.value.memory_event], [])
    content {
      apply_type = try(memory_event.value.apply_type, null)
    }
  }

  dynamic "anti_affinity" {
    for_each = try([each.value.anti_affinity], [])
    content {
      consider_anti_affinity = try(anti_affinity.value.consider_anti_affinity, null)
    }
  }

  dynamic "predictive_scaling" {
    for_each = try([each.value.predictive_scaling], [])
    content {
      dynamic "cpu" {
        for_each = try([predictive_scaling.value.cpu], [])
        content {
          enabled = try(cpu.value.enabled, null)
        }
      }
    }
  }

  dynamic "rollout_behavior" {
    for_each = try([each.value.rollout_behavior], [])
    content {
      type              = try(rollout_behavior.value.type, null)
      prefer_one_by_one = try(rollout_behavior.value.prefer_one_by_one, null)
    }
  }

  dynamic "jvm" {
    for_each = try([each.value.jvm], [])
    content {
      auto_instrument = try(jvm.value.auto_instrument, null)

      dynamic "memory" {
        for_each = try([jvm.value.memory], [])
        content {
          optimization = try(memory.value.optimization, null)
        }
      }
    }
  }

  dynamic "anomaly_detection" {
    for_each = try([each.value.anomaly_detection], [])
    content {
      dynamic "cpu_pressure" {
        for_each = try([anomaly_detection.value.cpu_pressure], [])
        content {
          cpu_stall_threshold_percentage = try(cpu_pressure.value.cpu_stall_threshold_percentage, null)
          min_pressured_pod_percentage   = try(cpu_pressure.value.min_pressured_pod_percentage, null)
        }
      }
      dynamic "infinite_memory_scaling" {
        for_each = try([anomaly_detection.value.infinite_memory_scaling], [])
        content {
          enabled = try(infinite_memory_scaling.value.enabled, null)
        }
      }
    }
  }

  dynamic "hpa_converters" {
    for_each = try(each.value.hpa_converters, [])
    content {
      type = hpa_converters.value.type
    }
  }

  dynamic "scope" {
    for_each = try([each.value.scope], [])
    content {
      preset = scope.value.preset
    }
  }

  depends_on = [
    helm_release.castai_workload_autoscaler,
    helm_release.castai_workload_autoscaler_self_managed,
    helm_release.castai_umbrella_cast_managed,
    helm_release.castai_umbrella_self_managed,
  ]
}

resource "castai_workload_custom_metrics_data_source" "this" {
  for_each = { for k, v in var.workload_custom_metrics_data_sources : k => v }

  cluster_id = castai_gke_cluster.castai_cluster.id
  name       = try(each.value.name, each.key)

  prometheus {
    url     = each.value.prometheus.url
    timeout = try(each.value.prometheus.timeout, null)
    presets = try(each.value.prometheus.presets, null)

    dynamic "metric" {
      for_each = try(each.value.prometheus.metrics, [])
      content {
        name  = metric.value.name
        query = metric.value.query
      }
    }
  }

  depends_on = [
    helm_release.castai_workload_autoscaler,
    helm_release.castai_workload_autoscaler_self_managed,
    helm_release.castai_umbrella_cast_managed,
    helm_release.castai_umbrella_self_managed,
  ]
}

# Cast AI Umbrella Helm release where Cast AI can manage the version of
# the chart being installed without Terraform detecting a drift on the version
# (has `ignore_changes = [version]`).
resource "helm_release" "castai_umbrella_cast_managed" {
  count            = local.install_umbrella_chart && !var.self_managed ? 1 : 0
  name             = "castai"
  namespace        = "castai-agent"
  create_namespace = true
  repository       = var.castai_helm_repository
  chart            = "castai"
  version          = var.umbrella_version

  timeout = 600

  # Necessary during the migration from standalone charts to Umbrella.
  # Will be turned off in the next release.
  # TODO: mention in that release that it's necessary to migrate to the previous one first.
  take_ownership = true

  values        = local.umbrella_values
  set           = local.umbrella_set
  set_sensitive = local.umbrella_set_sensitive

  lifecycle {
    ignore_changes = [set, version]
  }

  # Dependency on castai_agent is necessary so when changing var.umbrella_enabled to true,
  # the standalone helm_releases will be deleted before installing the Umbrella chart.
  depends_on = [helm_release.castai_agent]
}

# Cast AI Umbrella Helm release where Cast AI where the version of the chart
# installed is managed by Terraform (does NOT have `ignore_changes = [version]`)
resource "helm_release" "castai_umbrella_self_managed" {
  count            = local.install_umbrella_chart && var.self_managed ? 1 : 0
  name             = "castai"
  namespace        = "castai-agent"
  create_namespace = true
  repository       = var.castai_helm_repository
  chart            = "castai"
  version          = var.umbrella_version

  timeout = 600

  # Necessary during the migration from standalone charts to Umbrella.
  # Will be turned off in the next release.
  # TODO: mention in that release that it's necessary to migrate to the previous one first.
  take_ownership = true

  values        = local.umbrella_values
  set           = local.umbrella_set
  set_sensitive = local.umbrella_set_sensitive

  # Dependency on castai_agent is necessary so when changing var.umbrella_enabled to true,
  # the standalone helm_releases will be deleted before installing the Umbrella chart.
  depends_on = [helm_release.castai_agent]
}

resource "helm_release" "castai_agent" {
  count = local.install_standalone_charts ? 1 : 0

  name             = "castai-agent"
  repository       = var.castai_helm_repository
  chart            = "castai-agent"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.agent_version
  values  = var.agent_values

  set = concat(
    [
      {
        name  = "replicaCount"
        value = "2"
        }, {
        name  = "provider"
        value = "gke"
        }, {
        name  = "additionalEnv.STATIC_CLUSTER_ID"
        value = castai_gke_cluster.castai_cluster.id
        }, {
        name  = "createNamespace"
        value = "false"
      }
    ],
    // castai-agent chart requires "apiURL" on the top level, NOT under "castai.apiURL"
    local.castware_api_url != "" ? [{
      name  = "apiURL"
      value = local.castware_api_url
    }] : [],
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = concat(
    [
      // castai-agent chart requires "apiKey" on the top level, NOT under "castai.apiKey"
      {
        name  = "apiKey"
        value = castai_gke_cluster.castai_cluster.cluster_token
      }
    ],
  )
}

resource "helm_release" "castai_cluster_controller" {
  count = local.install_standalone_charts && !var.self_managed ? 1 : 0

  name             = "cluster-controller"
  repository       = var.castai_helm_repository
  chart            = "castai-cluster-controller"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.cluster_controller_version
  values  = var.cluster_controller_values

  set = concat(
    local.set_cluster_id,
    local.set_apiurl,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent]

  lifecycle {
    ignore_changes = [version]
  }
}

resource "helm_release" "castai_cluster_controller_self_managed" {
  count = local.install_standalone_charts && var.self_managed ? 1 : 0

  name             = "cluster-controller"
  repository       = var.castai_helm_repository
  chart            = "castai-cluster-controller"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.cluster_controller_version
  values  = var.cluster_controller_values


  set = concat(
    local.set_cluster_id,
    local.set_apiurl,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent]
}

resource "null_resource" "wait_for_cluster" {
  count = var.wait_for_cluster_ready ? 1 : 0
  depends_on = [
    helm_release.castai_agent,
    helm_release.castai_cluster_controller,
    helm_release.castai_cluster_controller_self_managed,
    helm_release.castai_umbrella_cast_managed,
    helm_release.castai_umbrella_self_managed,
  ]

  provisioner "local-exec" {
    environment = {
      API_KEY = var.castai_api_token
    }
    command = <<-EOT
        RETRY_COUNT=20
        POOLING_INTERVAL=30

        for i in $(seq 1 $RETRY_COUNT); do
            sleep $POOLING_INTERVAL
            curl -s ${var.api_url}/v1/kubernetes/external-clusters/${castai_gke_cluster.castai_cluster.id} -H "x-api-key: $API_KEY" | grep '"status"\s*:\s*"ready"' && exit 0
        done

        echo "Cluster is not ready after 10 minutes"
        exit 1
    EOT

    interpreter = ["bash", "-c"]
  }
}

resource "helm_release" "castai_evictor" {
  count = local.install_standalone_charts && !var.self_managed ? 1 : 0

  name             = "castai-evictor"
  repository       = var.castai_helm_repository
  chart            = "castai-evictor"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.evictor_version
  values  = var.evictor_values

  set = concat(
    [
      {
        name  = "castai-evictor-ext.enabled"
        value = "false"
      },
    ],
    local.evictor_enabled_set,
    local.evictor_enabled == false ? [
      {
        name  = "replicaCount"
        value = "0"
      }
    ] : [],
    local.set_pod_labels,
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent]

  lifecycle {
    ignore_changes = [set, version]
  }
}

resource "helm_release" "castai_evictor_self_managed" {
  count = local.install_standalone_charts && var.self_managed ? 1 : 0

  name             = "castai-evictor"
  repository       = var.castai_helm_repository
  chart            = "castai-evictor"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.evictor_version
  values  = var.evictor_values

  set = concat(
    [
      {
        name  = "castai-evictor-ext.enabled"
        value = "false"
      },
      {
        name  = "managedByCASTAI"
        value = "false"
      },
    ],
    local.evictor_enabled_set,
    local.evictor_enabled == false ? [
      {
        name  = "replicaCount"
        value = "0"
      }
    ] : [],
    local.set_pod_labels,
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent]
}

resource "helm_release" "castai_evictor_ext" {
  count = local.install_standalone_charts ? 1 : 0

  name             = "castai-evictor-ext"
  repository       = var.castai_helm_repository
  chart            = "castai-evictor-ext"
  namespace        = "castai-agent"
  create_namespace = false
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.evictor_ext_version
  values  = var.evictor_ext_values

  set = concat(
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_evictor, helm_release.castai_evictor_self_managed]
}

resource "helm_release" "castai_pod_pinner" {
  count = local.install_standalone_charts && !var.self_managed ? 1 : 0

  name             = "castai-pod-pinner"
  repository       = var.castai_helm_repository
  chart            = "castai-pod-pinner"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.pod_pinner_version
  values  = var.pod_pinner_values

  set = concat(
    [
      {
        name  = "replicaCount"
        value = "0"
      }
    ],
    local.set_cluster_id,
    local.set_apiurl,
    local.set_grpc_url,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent]

  lifecycle {
    ignore_changes = [version]
  }
}

resource "helm_release" "castai_pod_pinner_self_managed" {
  count = local.install_standalone_charts && var.self_managed ? 1 : 0

  name             = "castai-pod-pinner"
  repository       = var.castai_helm_repository
  chart            = "castai-pod-pinner"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.pod_pinner_version
  values  = var.pod_pinner_values

  set = concat(
    [
      {
        name  = "managedByCASTAI"
        value = "false"
      }
    ],
    local.set_cluster_id,
    local.set_apiurl,
    local.set_grpc_url,
    local.set_pod_labels,
    local.set_components_sets,
    try(var.autoscaler_settings.unschedulable_pods.pod_pinner.enabled, null) == false ? [
      {
        name  = "replicaCount"
        value = "0"
      }
    ] : [],
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent]
}

resource "helm_release" "castai_spot_handler" {
  count = local.install_standalone_charts ? 1 : 0

  name             = "castai-spot-handler"
  repository       = var.castai_helm_repository
  chart            = "castai-spot-handler"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.spot_handler_version
  values  = var.spot_handler_values

  set = concat(
    [
      {
        name  = "castai.provider"
        value = "gcp"
      },
      {
        name  = "createNamespace"
        value = "false"
      }
    ],
    local.set_apiurl,
    local.set_cluster_id,
    local.set_pod_labels,
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent]
}

resource "helm_release" "castai_kvisor" {
  count = local.install_standalone_charts && var.install_security_agent && !var.self_managed ? 1 : 0

  name             = "castai-kvisor"
  repository       = var.castai_helm_repository
  chart            = "castai-kvisor"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases

  values  = var.kvisor_values
  version = var.kvisor_version
  wait    = var.kvisor_wait

  lifecycle {
    ignore_changes = [version]
  }

  set = concat(
    local.set_cluster_id,
    local.set_kvisor_grpc_addr,
    local.set_components_sets,
    [for k, v in var.kvisor_controller_extra_args : {
      name  = "controller.extraArgs.${k}"
      value = v
    }],
  )

  set_sensitive = local.set_sensitive_apikey
}

resource "helm_release" "castai_kvisor_self_managed" {
  count = local.install_standalone_charts && var.install_security_agent && var.self_managed ? 1 : 0

  name             = "castai-kvisor"
  repository       = var.castai_helm_repository
  chart            = "castai-kvisor"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases

  values  = var.kvisor_values
  version = var.kvisor_version
  wait    = var.kvisor_wait

  set = concat(
    local.set_cluster_id,
    local.set_kvisor_grpc_addr,
    local.set_components_sets,
    [for k, v in var.kvisor_controller_extra_args : {
      name  = "controller.extraArgs.${k}"
      value = v
    }],
  )

  set_sensitive = local.set_sensitive_apikey
}

resource "helm_release" "castai_storage_autoscaler" {
  count = local.install_standalone_charts && var.install_storage_autoscaler && !var.self_managed ? 1 : 0

  name             = "castai-storage-autoscaler"
  repository       = var.castai_helm_repository
  chart            = "castai-storage-autoscaler"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.storage_autoscaler_version
  values  = var.storage_autoscaler_values

  lifecycle {
    ignore_changes = [version]
  }

  set = concat(
    local.set_cluster_id,
    [
      {
        name  = "castai.organizationID"
        value = castai_gke_cluster.castai_cluster.organization_id
      },
    ],
    local.set_apiurl,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey
}

resource "helm_release" "castai_storage_autoscaler_self_managed" {
  count = local.install_standalone_charts && var.install_storage_autoscaler && var.self_managed ? 1 : 0

  name             = "castai-storage-autoscaler"
  repository       = var.castai_helm_repository
  chart            = "castai-storage-autoscaler"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.storage_autoscaler_version
  values  = var.storage_autoscaler_values

  set = concat(
    local.set_cluster_id,
    [
      {
        name  = "castai.organizationID"
        value = castai_gke_cluster.castai_cluster.organization_id
      },
    ],
    local.set_apiurl,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey
}

#---------------------------------------------------#
# CAST.AI Workload Autoscaler configuration         #
#---------------------------------------------------#
resource "helm_release" "castai_workload_autoscaler" {
  count = local.install_standalone_charts && var.install_workload_autoscaler && !var.self_managed ? 1 : 0

  name             = "castai-workload-autoscaler"
  repository       = var.castai_helm_repository
  chart            = "castai-workload-autoscaler"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.workload_autoscaler_version
  values  = var.workload_autoscaler_values

  set = concat(
    [
      {
        name  = "castai.apiKeySecretRef"
        value = "castai-cluster-controller"
      },
      {
        name  = "castai.configMapRef"
        value = "castai-cluster-controller"
      },
    ],
    local.set_workload_autoscaler_keep_crds,
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent, helm_release.castai_cluster_controller]

  lifecycle {
    ignore_changes = [version]
  }
}

resource "helm_release" "castai_workload_autoscaler_self_managed" {
  count = local.install_standalone_charts && var.install_workload_autoscaler && var.self_managed ? 1 : 0

  name             = "castai-workload-autoscaler"
  repository       = var.castai_helm_repository
  chart            = "castai-workload-autoscaler"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.workload_autoscaler_version
  values  = var.workload_autoscaler_values

  set = concat(
    [
      {
        name  = "castai.apiKeySecretRef"
        value = "castai-cluster-controller"
      },
      {
        name  = "castai.configMapRef"
        value = "castai-cluster-controller"
      },
    ],
    local.set_workload_autoscaler_keep_crds,
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent, helm_release.castai_cluster_controller]
}

#----------------------------------------------------#
# CAST.AI Workload Autoscaler Exporter configuration #
#----------------------------------------------------#
resource "helm_release" "castai_workload_autoscaler_exporter" {
  count = local.install_standalone_charts && var.install_workload_autoscaler_exporter && !var.self_managed ? 1 : 0

  name             = "castai-workload-autoscaler-exporter"
  repository       = var.castai_helm_repository
  chart            = "castai-workload-autoscaler-exporter"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.workload_autoscaler_exporter_version
  values  = var.workload_autoscaler_exporter_values

  set = concat(
    [
      {
        name  = "castai.apiKeySecretRef"
        value = "castai-cluster-controller"
      },
      {
        name  = "castai.configMapRef"
        value = "castai-cluster-controller"
      },
    ],
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent, helm_release.castai_cluster_controller]

  lifecycle {
    ignore_changes = [version]
  }
}

resource "helm_release" "castai_workload_autoscaler_exporter_self_managed" {
  count = local.install_standalone_charts && var.install_workload_autoscaler_exporter && var.self_managed ? 1 : 0

  name             = "castai-workload-autoscaler-exporter"
  repository       = var.castai_helm_repository
  chart            = "castai-workload-autoscaler-exporter"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.workload_autoscaler_exporter_version
  values  = var.workload_autoscaler_exporter_values

  set = concat(
    [
      {
        name  = "castai.apiKeySecretRef"
        value = "castai-cluster-controller"
      },
      {
        name  = "castai.configMapRef"
        value = "castai-cluster-controller"
      },
    ],
    local.set_components_sets,
  )

  depends_on = [helm_release.castai_agent, helm_release.castai_cluster_controller]
}

#---------------------------------------------------#
# CAST.AI Pod Mutator configuration                 #
#---------------------------------------------------#
resource "helm_release" "castai_pod_mutator" {
  count = local.install_standalone_charts && var.install_pod_mutator && !var.self_managed ? 1 : 0

  name             = "castai-pod-mutator"
  repository       = var.castai_helm_repository
  chart            = "castai-pod-mutator"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.pod_mutator_version
  values  = var.pod_mutator_values

  set = concat(
    local.set_cluster_id,
    local.set_organization_id,
    local.set_apiurl,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent, helm_release.castai_cluster_controller]

  lifecycle {
    ignore_changes = [version]
  }
}

resource "helm_release" "castai_pod_mutator_self_managed" {
  count = local.install_standalone_charts && var.install_pod_mutator && var.self_managed ? 1 : 0

  name             = "castai-pod-mutator"
  repository       = var.castai_helm_repository
  chart            = "castai-pod-mutator"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.pod_mutator_version
  values  = var.pod_mutator_values

  set = concat(
    local.set_cluster_id,
    local.set_organization_id,
    local.set_apiurl,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent, helm_release.castai_cluster_controller]
}

resource "castai_autoscaler_policies" "castai_autoscaler_policies" {
  count = var.autoscaler_settings != null ? 1 : 0

  cluster_id  = castai_gke_cluster.castai_cluster.id
  enabled     = try(var.autoscaler_settings.enabled, null)
  scoped_mode = try(var.autoscaler_settings.scoped_mode, null)

  dynamic "unschedulable_pods" {
    for_each = try(var.autoscaler_settings.unschedulable_pods, null) != null ? [var.autoscaler_settings.unschedulable_pods] : []

    content {
      enabled                           = try(unschedulable_pods.value.enabled, null)
      partial_template_matching_enabled = try(unschedulable_pods.value.partial_template_matching_enabled, null)

      dynamic "pod_pinner" {
        for_each = try(unschedulable_pods.value.pod_pinner, null) != null ? [unschedulable_pods.value.pod_pinner] : []

        content {
          enabled = try(pod_pinner.value.enabled, null)
        }
      }
    }
  }

  dynamic "cluster_limits" {
    for_each = try(var.autoscaler_settings.cluster_limits, null) != null ? [var.autoscaler_settings.cluster_limits] : []

    content {
      enabled = try(cluster_limits.value.enabled, null)

      dynamic "cpu" {
        for_each = try(cluster_limits.value.cpu, null) != null ? [cluster_limits.value.cpu] : []

        content {
          min_cores = try(cpu.value.min_cores, null)
          max_cores = try(cpu.value.max_cores, null)
        }
      }
    }
  }

  dynamic "node_downscaler" {
    for_each = try(var.autoscaler_settings.node_downscaler, null) != null ? [var.autoscaler_settings.node_downscaler] : []

    content {
      empty_nodes_enabled = try(node_downscaler.value.empty_nodes_enabled, null)
      empty_nodes_delay   = try(node_downscaler.value.empty_nodes_delay, null)
    }
  }

  depends_on = [
    helm_release.castai_agent,
    helm_release.castai_evictor,
    helm_release.castai_evictor_self_managed,
    helm_release.castai_evictor_ext,
    helm_release.castai_pod_pinner,
    helm_release.castai_pod_pinner_self_managed
  ]
}

resource "castai_evictor" "castai_evictor" {
  count = var.evictor_settings != null ? 1 : 0

  cluster_id                             = castai_gke_cluster.castai_cluster.id
  enabled                                = try(var.evictor_settings.enabled, null)
  dry_run                                = try(var.evictor_settings.dry_run, null)
  aggressive_mode                        = try(var.evictor_settings.aggressive_mode, null)
  scoped_mode                            = try(var.evictor_settings.scoped_mode, null)
  cycle_interval                         = try(var.evictor_settings.cycle_interval, null)
  node_grace_period_minutes              = try(var.evictor_settings.node_grace_period_minutes, null)
  pod_eviction_failure_back_off_interval = try(var.evictor_settings.pod_eviction_failure_back_off_interval, null)
  ignore_pod_disruption_budgets          = try(var.evictor_settings.ignore_pod_disruption_budgets, null)
  arm64_supported                        = try(var.evictor_settings.arm64_supported, null)
  drain_timeout                          = try(var.evictor_settings.drain_timeout, null)
  drain_rollback_timeout                 = try(var.evictor_settings.drain_rollback_timeout, null)
  emit_node_related_pod_events           = try(var.evictor_settings.emit_node_related_pod_events, null)
  force_disable_karpenter_mode           = try(var.evictor_settings.force_disable_karpenter_mode, null)
  force_disable_live_migration           = try(var.evictor_settings.force_disable_live_migration, null)
  force_disable_pod_mutations            = try(var.evictor_settings.force_disable_pod_mutations, null)
  force_disable_woop                     = try(var.evictor_settings.force_disable_woop, null)
  max_target_nodes_per_cycle             = try(var.evictor_settings.max_target_nodes_per_cycle, null)
  min_target_nodes_per_cycle             = try(var.evictor_settings.min_target_nodes_per_cycle, null)
  pricing_awareness_enabled              = try(var.evictor_settings.pricing_awareness_enabled, null)
  soft_tainting                          = try(var.evictor_settings.soft_tainting, null)
  target_node_percentage                 = try(var.evictor_settings.target_node_percentage, null)
  windows                                = try(var.evictor_settings.windows, null)

  dynamic "pricing_model" {
    for_each = local.evictor_pricing_model
    content {
      base_cpu_cost = try(pricing_model.value.base_cpu_cost, null)
      base_mem_cost = try(pricing_model.value.base_mem_cost, null)
      spot_discount = try(pricing_model.value.spot_discount, null)
    }
  }

}

resource "helm_release" "castai_ai_optimizer_proxy" {
  count = var.install_ai_optimizer && !var.self_managed ? 1 : 0

  name             = "castai-ai-optimizer-proxy"
  repository       = var.castai_helm_repository
  chart            = "castai-ai-optimizer-proxy"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.ai_optimizer_version
  values  = var.ai_optimizer_values

  set = concat(
    local.set_cluster_id,
    local.set_apiurl,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [
    helm_release.castai_agent,
    helm_release.castai_cluster_controller,
    helm_release.castai_umbrella_cast_managed,
  ]

  lifecycle {
    ignore_changes = [version]
  }
}

resource "helm_release" "castai_ai_optimizer_proxy_self_managed" {
  count = var.install_ai_optimizer && var.self_managed ? 1 : 0

  name             = "castai-ai-optimizer-proxy"
  repository       = var.castai_helm_repository
  chart            = "castai-ai-optimizer-proxy"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.ai_optimizer_version
  values  = var.ai_optimizer_values

  set = concat(
    local.set_cluster_id,
    local.set_apiurl,
    local.set_pod_labels,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [
    helm_release.castai_agent,
    helm_release.castai_cluster_controller_self_managed,
    helm_release.castai_umbrella_self_managed,
  ]
}

resource "helm_release" "castai_live" {
  count = local.install_standalone_charts && var.install_live ? 1 : 0

  name             = "castai-live"
  repository       = var.castai_helm_repository
  chart            = "castai-live"
  namespace        = "castai-agent"
  create_namespace = true
  cleanup_on_fail  = true
  upgrade_install  = var.overwrite_existing_helm_releases
  wait             = true

  version = var.live_version
  values  = var.live_values

  set = concat(
    local.set_cluster_id,
    local.set_apiurl,
    local.set_components_sets,
  )

  set_sensitive = local.set_sensitive_apikey

  depends_on = [helm_release.castai_agent]
}

data "google_container_cluster" "gke" {
  count = var.install_omni && !var.self_managed ? 1 : 0

  name     = var.gke_cluster_name
  location = var.gke_cluster_location
  project  = var.project_id
}

data "google_compute_subnetwork" "gke_subnet" {
  count = var.install_omni && !var.self_managed ? 1 : 0

  name    = element(split("/", data.google_container_cluster.gke[0].subnetwork), length(split("/", data.google_container_cluster.gke[0].subnetwork)) - 1)
  region  = local.cluster_region
  project = var.project_id
}

module "castai_omni_cluster" {
  count   = var.install_omni && !var.self_managed ? 1 : 0
  source  = "castai/omni-cluster/castai"
  version = "~> 2.0"

  k8s_provider    = "gke"
  api_url         = var.api_url
  api_token       = var.castai_api_token
  organization_id = castai_gke_cluster.castai_cluster.organization_id
  cluster_id      = castai_gke_cluster.castai_cluster.id
  cluster_name    = var.gke_cluster_name

  api_server_address    = data.google_container_cluster.gke[0].endpoint
  pod_cidr              = data.google_container_cluster.gke[0].cluster_ipv4_cidr
  service_cidr          = data.google_container_cluster.gke[0].services_ipv4_cidr
  reserved_subnet_cidrs = [data.google_compute_subnetwork.gke_subnet[0].ip_cidr_range]

  depends_on = [
    helm_release.castai_agent,
    helm_release.castai_cluster_controller,
    helm_release.castai_cluster_controller_self_managed,
    helm_release.castai_umbrella_cast_managed,
    helm_release.castai_umbrella_self_managed,
  ]
}
