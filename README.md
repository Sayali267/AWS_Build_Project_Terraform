# 🌿 AWS Build Fellowship – Terraform Infrastructure Project (GreenShield)

This project was completed as part of the **AWS Build Project Fellowship** program.  
It demonstrates how to design, provision, and manage a **highly available, secure, and scalable 3-tier web application architecture on AWS** using **Terraform (Infrastructure as Code)**.

---

## 🚀 Project Overview

The **GreenShield Infrastructure** automates the deployment of a production-grade environment consisting of:

- **VPC** with public and private subnets across multiple Availability Zones  
- **Internet Gateway** and **NAT Gateways** for secure egress traffic  
- **Application Load Balancer (ALB)** routing traffic to the web tier  
- **Auto Scaling Groups (ASGs)** for Web and App EC2 instances  
- **RDS MySQL Database** in private subnets  
- **S3 Bucket** for documentation or static asset storage  
- **CloudWatch Alarms & SNS Topics** for monitoring and notifications  
- **IAM Roles & Instance Profiles** for secure access  
- **Security Groups** following least-privilege principles  

All AWS resources are **provisioned, tagged, and parameterized** using Terraform for consistency and reusability.

---

## 🏗️ Architecture Diagram

```
                ┌────────────────────────────┐
                │       Route 53 (DNS)       │
                └──────────────┬─────────────┘
                               │
                  ┌────────────▼────────────┐
                  │ Application LoadBalancer│
                  └────────────┬────────────┘
                               │
           ┌───────────────────┴───────────────────┐
           │                                       │
     ┌─────▼──────┐                        ┌───────▼──────┐
     │ Web Tier    │ (Auto Scaling)         │ App Tier     │ (Flask API, Auto Scaling)
     │ EC2 + NGINX │                        │ EC2 + Flask  │
     └─────┬──────┘                        └───────┬──────┘
           │                                       │
           └──────────────────┬────────────────────┘
                              │
                       ┌──────▼───────┐
                       │ RDS MySQL DB │
                       └──────────────┘
                              │
                       ┌──────▼───────┐
                       │  S3 Storage  │
                       └──────────────┘
```

---

## ⚙️ Setup & Usage

### 1️⃣ Prerequisites
- AWS account with programmatic access
- Terraform ≥ 1.3
- AWS CLI configured (`aws configure`)

---

### 2️⃣ Clone the Repository
```bash
git clone https://github.com/Sayali267/AWS-Build-Fellowship-Terraform.git
cd AWS-Build-Fellowship-Terraform
```

---

### 3️⃣ Initialize Terraform
```bash
terraform init
```

---

### 4️⃣ Create a Local Variables File
Copy the example and update your password locally:
```bash
cp terraform.tfvars.example terraform.tfvars
```

In `terraform.tfvars`, set:
```hcl
rds_password = "YourStrongPassword123!"
allow_ssh_cidr = "Your.IP.Address/32"
```
💡 **Never commit this file** — it’s ignored by `.gitignore`.

---

### 5️⃣ Plan and Apply Infrastructure
```bash
terraform plan -var-file="terraform.tfvars"
terraform apply -var-file="terraform.tfvars"
```

After a few minutes, Terraform will output the ALB DNS name.

Visit:
```
http://<alb_dns_name>
```
You’ll see **NGINX up and running**.

---

### 6️⃣ Cleanup
When finished:
```bash
terraform destroy -var-file="terraform.tfvars"
```
This removes all created AWS resources to avoid extra cost.

---

## 🧩 Technologies Used
- **Terraform**
- **AWS EC2, ALB, RDS, S3, VPC, IAM, CloudWatch, SNS**
- **NGINX**
- **Flask (Python app template)**
- **GitHub for version control**

---

## 🏅 AWS Build Fellowship Recognition
This project was built as part of the **AWS Build Project Fellowship**, showcasing end-to-end deployment automation skills in Terraform and AWS cloud infrastructure design.

---

## 👩‍💻 Author
**Sayali Arun Bhongade**  
🎓 Master of Computer Science – Illinois Institute of Technology  
🌐 [LinkedIn](https://www.linkedin.com/in/sayalibhongade/) | [GitHub](https://github.com/Sayali267)  

---

## 🪪 License
MIT License – you’re welcome to fork, learn, and build upon it.
