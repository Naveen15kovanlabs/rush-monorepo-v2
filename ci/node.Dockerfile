FROM node:24-bookworm-slim
WORKDIR /srv
COPY --chown=node:node app/ ./
ARG ENTRY
ENV NODE_ENV=production ENTRY=$ENTRY
USER node
CMD ["sh", "-c", "exec node \"$ENTRY\""]
