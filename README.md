# Wisecow on Kubernetes: Containerisation, CI/CD and TLS

Wisecow is a small shell application that serves a random quote, spoken by a cow, over HTTP on port 4499. This repository contains the DevOps work done around it: a Dockerfile, Kubernetes manifests, a GitHub Actions CI/CD pipeline and TLS, plus two Bash scripts for the scripting task.

Original application: https://github.com/nyrahul/wisecow

## Architecture

```
git push --> GitHub Actions
               |-- build-and-push (GitHub runner): build image, push to Docker Hub
               '-- deploy (self-hosted runner on EC2): kubectl apply + rollout

Browser --HTTPS--> NGINX Ingress (TLS terminated) --> Service --> Wisecow pods (x2)
```

| Part | Tool |
|---|---|
| Container image | Docker (Ubuntu 22.04 base) |
| Registry | Docker Hub (`prachetkate111/wisecow`) |
| Cluster | minikube on an AWS EC2 instance (Amazon Linux 2023, t3.medium) |
| CI/CD | GitHub Actions with a self-hosted runner on the EC2 instance |
| TLS | NGINX Ingress with a self-signed certificate |

## Repository layout

```
.
├── wisecow.sh                  # the application
├── Dockerfile                  # container image
├── k8s/
│   ├── deployment.yaml         # 2 replicas of the app
│   ├── service.yaml            # ClusterIP service (80 -> 4499)
│   └── ingress.yaml            # HTTPS ingress for wisecow.local
├── .github/workflows/ci-cd.yml # build, push and deploy pipeline
└── scripts/
    ├── health_check.sh         # application health checker
    └── log_analyzer.sh         # web server log analyzer
```

## Problem 1: Containerisation and deployment

### 1. Dockerfile
The image installs `fortune-mod`, `cowsay` and `netcat-openbsd` (the script uses `nc -lN`, which needs the OpenBSD variant), copies `wisecow.sh` and starts it on port 4499.

```bash
docker build -t wisecow:local .
docker run -d -p 4499:4499 wisecow:local
curl localhost:4499
```

### 2. Kubernetes manifests
```bash
kubectl apply -f k8s/deployment.yaml -f k8s/service.yaml
kubectl get pods
kubectl port-forward svc/wisecow-service 8080:80
curl localhost:8080
```

### 3. TLS (challenge goal)
Wisecow only speaks plain HTTP, so TLS is terminated at the NGINX Ingress. A self-signed certificate is created locally and stored as a Kubernetes secret. The private key is never committed to the repository.

```bash
minikube addons enable ingress

openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls.key -out tls.crt \
  -subj "/CN=wisecow.local" -addext "subjectAltName=DNS:wisecow.local"

kubectl create secret tls wisecow-tls --key tls.key --cert tls.crt
kubectl apply -f k8s/ingress.yaml

curl -kv --resolve wisecow.local:443:$(minikube ip) https://wisecow.local
```
The `-k` flag is needed only because the certificate is self-signed.

### 4. CI/CD pipeline (challenge goal)
`.github/workflows/ci-cd.yml` runs on every push to `main`:

1. **build-and-push**: builds the image and pushes it to Docker Hub with the tags `latest` and the commit SHA.
2. **deploy**: runs on a self-hosted runner on the EC2 instance, applies the manifests, restarts the deployment and waits for the rollout to finish.

Required repository secrets: `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`.

A self-hosted runner is used because GitHub's hosted runners cannot reach a cluster running on a private EC2 instance.

## Problem 2: Scripts (objectives 3 and 4)

### Application health checker: `scripts/health_check.sh`
Checks an application's HTTP status code. A 2xx or 3xx response means UP. Anything else, or no response, means DOWN after a configurable number of retries. Results are printed and appended to a log file, and the exit code is 0 for UP and 1 for DOWN.

```bash
bash scripts/health_check.sh -u http://localhost:8080
bash scripts/health_check.sh -u https://wisecow.local -k -t 5 -r 3
```

### Log file analyzer: `scripts/log_analyzer.sh`
Summarises an nginx or Apache access log: total requests, 404 count, status code classes, top requested pages, top IP addresses and the pages that returned 404.

```bash
bash scripts/log_analyzer.sh /var/log/nginx/access.log
bash scripts/log_analyzer.sh access.log 10
```

## Screenshots



| Step | Screenshot |
|---|---|
| App in the browser | ![app](app.png) |
| Pods running | ![pods](pods.png) |
| TLS handshake and HTTP 200 | ![tls](tls.png) |
| Green pipeline run | ![pipeline](pipeline.png) |

## Author
Prachet Kate
