#!/usr/bin/env bash
# Creates the preemptible H100 VM `flux-lora-h100` in `default-${NEBIUS_PROJECT_ID:?}-north1`. The command is the "View code"
# output of the Nebius console. The pricing policy `h100-max-2usd` sets a maximum of 2.00 USD for each GPU hour.
nebius compute v1 instance create \
  --parent-id ${NEBIUS_PROJECT_ID:?} \
  --name flux-lora-h100 \
  --resources-platform gpu-h100-sxm \
  --resources-preset 1gpu-16vcpu-200gb \
  --network-interfaces '[{"subnetId":"${NEBIUS_SUBNET_ID:?}","name":"eth0","ipAddress":{},"publicIpAddress":{"static":true},"securityGroups":[{"id":"${NEBIUS_SECURITY_GROUP_ID:?}"}]}]' \
  --boot-disk-attach-mode read_write \
  --boot-disk-managed-disk-name flux-lora-h100-boot-disk \
  --boot-disk-managed-disk-size-bytes 322122547200 \
  --boot-disk-managed-disk-block-size-bytes 4096 \
  --boot-disk-managed-disk-type network_ssd \
  --boot-disk-managed-disk-source-image-family-image-family ubuntu24.04-cuda13.0 \
  --boot-disk-device-id boot-disk \
  --cloud-init-user-data $'users:
 - name: jlamperez
   sudo: ALL=(ALL) NOPASSWD:ALL
   shell: /bin/bash
   ssh_authorized_keys:
    - ${SSH_PUBLIC_KEY:?}' \
  --recovery-policy fail \
  --preemptible-on-preemption stop \
  --reservation-policy-policy forbid \
  --spot-pricing-policy-id ${NEBIUS_PRICING_POLICY_ID:?}
