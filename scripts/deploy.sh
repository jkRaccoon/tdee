#!/usr/bin/env bash
# tdee 도구를 bal.pe.kr 버킷의 tools/tdee/ prefix 로 배포.
# BalHub 스택 outputs(BucketName/DistributionId)을 재사용.
# subdir-migrate.sh 가 자동 생성한 파일 — pregweek 파일럿 scripts/deploy.sh 패턴 이식.
set -euo pipefail

TOOL="tdee"
SITE_DIR="/Users/jikwangkim/work/balpekr/tdee"
STACK_NAME="BalHub"
AWS_REGION="${AWS_REGION:-ap-northeast-2}"
export AWS_PROFILE="raccoon"

cd "$SITE_DIR"
[[ -d node_modules ]] || npm install --prefer-offline --no-audit --no-fund
BUILD_TARGET=subdir npm run build

BUCKET=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$AWS_REGION" --profile "$AWS_PROFILE" \
  --query 'Stacks[0].Outputs[?OutputKey==`BucketName`].OutputValue' --output text)
DIST=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$AWS_REGION" --profile "$AWS_PROFILE" \
  --query 'Stacks[0].Outputs[?OutputKey==`DistributionId`].OutputValue' --output text)

echo "==> sync dist/ → s3://$BUCKET/tools/$TOOL/ (--delete: 이 prefix 한정)"
aws s3 sync "dist/" "s3://$BUCKET/tools/$TOOL/" --delete --profile "$AWS_PROFILE"
# sync 는 .txt 를 charset 없는 text/plain 으로 올려 llms.txt 한글이 깨진다(2026-12-06) → charset 붙여 다시 올림
aws s3 cp "dist/" "s3://$BUCKET/tools/$TOOL/" --recursive --exclude '*' --include '*.txt' \
  --content-type 'text/plain; charset=utf-8' --only-show-errors --profile "$AWS_PROFILE"

echo "==> invalidate /tools/$TOOL/*"
if [[ -n "${SKIP_INVALIDATION:-}" ]]; then
  echo "    SKIP_INVALIDATION=1 — 무효화 생략(일괄 배포는 끝에 /tools/* 한 번, 2026-11 무료 한도 초과 대응)"
else
  aws cloudfront create-invalidation --distribution-id "$DIST" --paths "/tools/$TOOL/*" --profile "$AWS_PROFILE" --output text >/dev/null
fi
echo "==== $TOOL 배포 완료: https://bal.pe.kr/tools/$TOOL/ ===="
