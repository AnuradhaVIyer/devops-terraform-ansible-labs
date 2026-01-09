# Assignment36_MiniFinance_<Anuradha_Iyer>

## Overview
This project provisions an Azure Ubuntu VM using Terraform and deploys a static website (mini_finance) using Ansible.
Flow: **Terraform** (infra) → **Ansible** (configuration & deploy) → **Verify** (HTTP 200).

## Folder layout
mini-finance
├── README.md
├── ansible
│   ├── inventory.ini
│   └── site.yml
└── terraform
    ├── main.tf
    ├── outputs.tf
    ├── providers.tf
    └── variables.tf


## Prerequisites
- Local machine: Terraform (v1.x), Ansible (2.9+), Azure CLI (az), SSH client
- Azure subscription and permission to create resources
- SSH keypair (private key on controller, public key to be used by Terraform/VM)
- Internet access from VM (for `git clone` over HTTPS)

## Terraform (create infra)
1. `cd terraform`
2. Ensure `providers.tf` has Azure provider config and `variables.tf` contains sensible defaults.
3. Initialize and apply:
```bash
terraform init
terraform plan
terraform apply -auto-approve

terraform output
# Example outputs to screenshot: public_ip, resource_group, network_security_group
![alt text](image.png)

## Ansible - inventory.ini
Fill ansible/inventory.ini with the public/private IP
[web]
10.0.3.4

[web:vars]
ansible_user=azureuser
ansible_ssh_private_key_file=~/.ssh/id_rsa_azure

## ansible/site.yml should be a multi-play file implementing:

Install: ensure Nginx installed and running

Deploy: clone repo to /home/azureuser/mini_finance as azureuser, copy contents to /var/www/html (use remote_src: yes) and set ownership to www-data

Verify: restart/reload Nginx, wait_for port 80, and uri to check HTTP 200

## Run the playbook:
ansible-playbook -i ansible/inventory.ini ansible/site.yml -vvv

## Passwordless SSH check (screenshot):

ssh azureuser@<public/private_ip> "hostname"

![alt text](image-1.png)

## `ansible-playbook -i inventory.ini site.yml (HTTP 200 + assertion OK)
![alt text](image-2.png)

## Browser hitting http://<public-ip>/
![alt text](image-3.png)
