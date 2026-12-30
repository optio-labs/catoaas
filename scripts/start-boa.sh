
export BAO_ADDR=http://127.0.0.1:8200
export BAO_TOKEN=s.XXXXXXXXXXXXXXXXXXXXXXXXXXXXX


bao operator init -address=http://127.0.0.1:8200 -key-shares=5 -key-threshold=3
bao audit enable file file_path=/var/log/openbao/audit.log
bao operator unseal -address=http://127.0.0.1:8200
bao operator unseal -address=http://127.0.0.1:8200
bao operator unseal -address=http://127.0.0.1:8200
bao secrets enable -path=secret kv-v2 

